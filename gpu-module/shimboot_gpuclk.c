// SPDX-License-Identifier: GPL-2.0
/*
 * The shim kernel's panfrost cannot do frequency scaling with two supplies, so
 * the MT8186 GPU stays at its 299 MHz boot clock. This sets a fixed speed from
 * the chip's own operating-point table (device tree), nothing above it.
 * All changes are in RAM; a reboot undoes them.
 *
 * Load after panfrost has bound, then: echo 700 > .../parameters/mhz
 */
#include <linux/clk.h>
#include <linux/delay.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/of_platform.h>
#include <linux/platform_device.h>
#include <linux/regulator/consumer.h>

#define GPU_PATH "/soc/mali@13040000"

/* opp-table of mt8186 GPU; 900+ use the highest (all speed bins) voltages */
static const struct opp {
	unsigned int mhz;
	int vgpu, vsram;
} opps[] = {
	{ 299, 612500, 850000 }, { 332, 625000, 850000 },
	{ 366, 637500, 850000 }, { 400, 643750, 850000 },
	{ 434, 656250, 850000 }, { 484, 668750, 850000 },
	{ 535, 687500, 850000 }, { 586, 700000, 850000 },
	{ 637, 712500, 850000 }, { 690, 737500, 850000 },
	{ 743, 756250, 856250 }, { 796, 781250, 881250 },
	{ 850, 800000, 900000 }, { 900, 850000, 950000 },
	{ 950, 900000, 1000000 }, { 1000, 950000, 1050000 },
};

static struct clk *mux, *pll, *main_parent, *sub_parent;
static struct regulator *vgpu, *vsram;
static unsigned int want;
static bool ready;

static unsigned int cur_mhz(void)
{
	return clk_get_rate(pll) / 1000000;
}

static int set_volts(const struct opp *o)
{
	bool up = o->vgpu > regulator_get_voltage(vgpu);
	int ret;

	/* keep sram above logic at every moment */
	ret = up ? regulator_set_voltage(vsram, o->vsram, o->vsram) :
		   regulator_set_voltage(vgpu, o->vgpu, o->vgpu);
	if (!ret)
		ret = up ? regulator_set_voltage(vgpu, o->vgpu, o->vgpu) :
			   regulator_set_voltage(vsram, o->vsram, o->vsram);
	usleep_range(200, 400);
	return ret;
}

static int set_clock(unsigned int mhz)
{
	int ret, back;

	ret = clk_set_parent(mux, sub_parent);
	if (ret)
		return ret;
	ret = clk_set_rate(pll, mhz * 1000000UL);
	usleep_range(50, 100);
	back = clk_set_parent(mux, main_parent);
	return ret ? ret : back;
}

static int apply(unsigned int mhz)
{
	int i, t, ret = 0;
	const int n = ARRAY_SIZE(opps);

	for (t = 0; t < n && opps[t].mhz != mhz; t++)
		;
	if (t == n)
		return -EINVAL;
	/* start from the table row nearest above the current clock */
	for (i = 0; i < n - 1 && opps[i].mhz < cur_mhz(); i++)
		;
	while (!ret && cur_mhz() != mhz) {
		if (i < t)
			i++;
		else if (i > t)
			i--;
		if (opps[i].mhz > cur_mhz()) {
			ret = set_volts(&opps[i]);
			if (!ret)
				ret = set_clock(opps[i].mhz);
		} else {
			ret = set_clock(opps[i].mhz);
			if (!ret)
				ret = set_volts(&opps[i]);
		}
		if (i == t)
			break;
	}
	pr_info("shimboot_gpuclk: %u MHz, vgpu %d uV, vsram %d uV (%d)\n",
		cur_mhz(), regulator_get_voltage(vgpu),
		regulator_get_voltage(vsram), ret);
	return ret;
}

static int mhz_set(const char *val, const struct kernel_param *kp)
{
	unsigned int v;
	int ret = kstrtouint(val, 10, &v);

	if (ret)
		return ret;
	if (!ready) {
		want = v;	/* given on the insmod line */
		return 0;
	}
	return apply(v);	/* sysfs writes are serialised by param_lock */
}

static int mhz_get(char *buf, const struct kernel_param *kp)
{
	return sprintf(buf, "%u\n", ready ? cur_mhz() : 0);
}

static const struct kernel_param_ops mhz_ops = { .set = mhz_set, .get = mhz_get };
module_param_cb(mhz, &mhz_ops, NULL, 0644);

static void put_all(void)
{
	struct clk *c[] = { mux, pll, main_parent, sub_parent };
	int i;

	for (i = 0; i < ARRAY_SIZE(c); i++)
		if (!IS_ERR_OR_NULL(c[i]))
			clk_put(c[i]);
	if (!IS_ERR_OR_NULL(vgpu))
		regulator_put(vgpu);
	if (!IS_ERR_OR_NULL(vsram))
		regulator_put(vsram);
}

static int __init shimboot_gpuclk_init(void)
{
	struct platform_device *pdev;
	struct device_node *np;
	int ret = -ENODEV;

	np = of_find_node_by_path(GPU_PATH);
	if (!np)
		return -ENODEV;
	pdev = of_find_device_by_node(np);
	if (!pdev)
		goto out_node;

	mux = of_clk_get_by_name(np, "clk_mux");
	pll = of_clk_get_by_name(np, "clk_pll_src");
	main_parent = of_clk_get_by_name(np, "clk_main_parent");
	sub_parent = of_clk_get_by_name(np, "clk_sub_parent");
	vgpu = regulator_get(&pdev->dev, "mali");
	vsram = regulator_get(&pdev->dev, "sram");
	if (IS_ERR(mux) || IS_ERR(pll) || IS_ERR(main_parent) ||
	    IS_ERR(sub_parent) || IS_ERR(vgpu) || IS_ERR(vsram)) {
		pr_err("shimboot_gpuclk: clock or regulator missing\n");
		put_all();
		goto out_node;
	}
	pr_info("shimboot_gpuclk: now %u MHz, spare clock %lu MHz\n",
		cur_mhz(), clk_get_rate(sub_parent) / 1000000);
	ready = true;
	ret = 0;
	if (want && apply(want))
		pr_warn("shimboot_gpuclk: could not set %u MHz\n", want);
out_node:
	/* no of_node_put: it does not exist without OF_DYNAMIC */
	return ret;
}

static void __exit shimboot_gpuclk_exit(void)
{
	apply(opps[0].mhz);
	put_all();
}

module_init(shimboot_gpuclk_init);
module_exit(shimboot_gpuclk_exit);

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Set the MT8186 GPU clock from its operating-point table");
