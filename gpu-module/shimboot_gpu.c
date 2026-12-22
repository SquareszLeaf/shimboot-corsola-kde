// SPDX-License-Identifier: GPL-2.0
/*
 * ChromeOS 5.15 shim kernels ship a working built-in panfrost driver but
 * suffix every compatible with "-CHROMIUM" so it never binds. Relabel the
 * MT8186 GPU node in memory so that driver accepts it. Nothing on disk or in
 * firmware changes; a reboot undoes it.
 *
 * Load while the GPU is unbound from "mali", then bind it to "panfrost".
 */
#include <linux/module.h>
#include <linux/of.h>
#include <linux/slab.h>

#define GPU_PATH "/soc/mali@13040000"

static int set_prop(struct device_node *np, const char *name,
		    const void *val, int len)
{
	struct property *p = of_find_property(np, name, NULL);
	void *copy;

	if (!p)
		return -ENOENT;
	copy = kmemdup(val, len, GFP_KERNEL);
	if (!copy)
		return -ENOMEM;
	p->value = copy;	/* old value stays valid for existing readers */
	p->length = len;
	return 0;
}

static int __init shimboot_gpu_init(void)
{
	static const char compat[] = "mediatek,mt8183-mali-CHROMIUM";
	/* panfrost enables the first clock and the one named "bus" (the GPU gate) */
	static const char clocks[] =
		"clk_mux\0clk_pll_src\0clk_main_parent\0clk_sub_parent\0bus";
	/* the mt8183 profile wants 3 power domains; MT8186 has 2, so repeat one */
	static const char pd_names[] = "core0\0core1\0core2";
	struct device_node *np;
	struct property *pd;
	__be32 domains[6];
	int ret;

	np = of_find_node_by_path(GPU_PATH);
	if (!np)
		return -ENODEV;
	ret = -ENODEV;
	if (!of_device_is_compatible(np, "mediatek,mt8186-mali"))
		goto out;
	pd = of_find_property(np, "power-domains", NULL);
	ret = -EINVAL;
	if (!pd || pd->length != 4 * sizeof(__be32))
		goto out;
	memcpy(domains, pd->value, 4 * sizeof(__be32));
	domains[4] = domains[2];
	domains[5] = domains[3];

	ret = set_prop(np, "clock-names", clocks, sizeof(clocks));
	if (!ret)
		ret = set_prop(np, "power-domains", domains, sizeof(domains));
	if (!ret)
		ret = set_prop(np, "power-domain-names", pd_names, sizeof(pd_names));
	if (!ret)
		ret = set_prop(np, "compatible", compat, sizeof(compat));
	if (!ret)
		pr_info("shimboot_gpu: GPU node relabelled for panfrost\n");
out:
	/* node ref intentionally kept: the relabelled node stays in use */
	return ret;
}
module_init(shimboot_gpu_init);
/* no module_exit: the node points at our allocations, so stay loaded */

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Let the built-in panfrost driver bind the MT8186 GPU");
