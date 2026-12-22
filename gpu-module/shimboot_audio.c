// SPDX-License-Identifier: GPL-2.0
/*
 * The shim kernel's SOF driver is older than the sound DSP firmware and
 * topology, so the whole sound card fails to register. The machine driver
 * also supports running without the DSP: it does so when the "mediatek,adsp"
 * property is missing from the sound node. Remove it in memory. Nothing on
 * disk or in firmware changes; a reboot undoes it.
 *
 * Load, then bind "sound" to the mt8186_mt6366_rt1019_rt5682s driver.
 */
#include <linux/module.h>
#include <linux/of.h>

static int __init shimboot_audio_init(void)
{
	struct device_node *np = of_find_node_by_path("/sound");
	struct property *p;
	int ret;

	/* the shim kernel does not export of_node_put; one kept ref is harmless */
	if (!np)
		return -ENODEV;
	if (!of_device_is_compatible(np, "mediatek,mt8186-mt6366-rt1019-rt5682s-sound"))
		return -ENODEV;
	p = of_find_property(np, "mediatek,adsp", NULL);
	ret = p ? of_remove_property(np, p) : 0;
	if (!ret)
		pr_info("shimboot_audio: sound card set to run without the DSP\n");
	return ret;
}
module_init(shimboot_audio_init);

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Run the MT8186 sound card without its DSP");
