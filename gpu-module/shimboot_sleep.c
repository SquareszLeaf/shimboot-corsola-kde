// SPDX-License-Identifier: GPL-2.0
/*
 * When Linux suspends, it tells the embedded controller (EC), which then
 * expects the chip's sleep signal within a default time. With the shim kernel
 * that signal never comes, so the EC wakes the machine after some 15 seconds
 * (last_resume_result = 0x80000000). The EC protocol has a value for "no
 * timeout", but this kernel always sends the default. Fill it in.
 */
#include <linux/module.h>
#include <linux/kprobes.h>
#include <linux/platform_data/cros_ec_commands.h>
#include <linux/platform_data/cros_ec_proto.h>

static int sleep_pre(struct kprobe *p, struct pt_regs *regs)
{
	struct cros_ec_command *msg = (struct cros_ec_command *)regs->regs[1];
	struct ec_params_host_sleep_event_v1 *req;

	if (!msg || msg->command != EC_CMD_HOST_SLEEP_EVENT ||
	    msg->version != 1 || msg->outsize != sizeof(*req))
		return 0;
	req = (struct ec_params_host_sleep_event_v1 *)msg->data;
	if (req->sleep_event == HOST_SLEEP_EVENT_S3_SUSPEND ||
	    req->sleep_event == HOST_SLEEP_EVENT_S0IX_SUSPEND ||
	    req->sleep_event == HOST_SLEEP_EVENT_S3_WAKEABLE_SUSPEND)
		req->suspend_params.sleep_timeout_ms = EC_HOST_SLEEP_TIMEOUT_INFINITE;
	return 0;
}

static struct kprobe kp = {
	.symbol_name = "cros_ec_cmd_xfer_status",
	.pre_handler = sleep_pre,
};

static int __init shimboot_sleep_init(void)
{
	int ret = register_kprobe(&kp);

	if (!ret)
		pr_info("shimboot_sleep: EC sleep timeout disabled\n");
	return ret;
}
module_init(shimboot_sleep_init);
/* no module_exit: stays loaded */

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Stop the EC from ending suspend early");
