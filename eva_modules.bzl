# SPDX-License-Identifier: GPL-2.0-only

"""Kalama LE EVA module and distribution targets."""

load(
    "//build/kernel/kleaf:kernel.bzl",
    "ddk_module",
    "kernel_module_group",
)
load("@rules_pkg//pkg:install.bzl", "pkg_install")
load("@rules_pkg//pkg:mappings.bzl", "pkg_files", "strip_prefix")

# Preserve the source and link order from msm/Kbuild.
_EVA_SRCS = [
    "msm/eva/cvp.c",
    "msm/eva/msm_cvp_ioctl.c",
    "msm/eva/msm_cvp_platform.c",
    "msm/eva/msm_cvp_common.c",
    "msm/eva/msm_cvp_core.c",
    "msm/eva/msm_cvp.c",
    "msm/eva/cvp_smem.c",
    "msm/eva/msm_cvp_debug.c",
    "msm/eva/msm_cvp_res_parse.c",
    "msm/eva/cvp_dump.c",
    "msm/eva/cvp_hfi.c",
    "msm/eva/hfi_response_handler.c",
    "msm/eva/hfi_packetization.c",
    "msm/eva/cvp_core_hfi.c",
    "msm/eva/msm_cvp_clocks.c",
    "msm/eva/msm_cvp_dsp.c",
    "msm/eva/msm_cvp_buf.c",
    "msm/eva/msm_cvp_synx.c",
    "msm/eva/cvp_fw_load.c",
    "msm/eva/vm/cvp_vm_main.c",
    "msm/eva/vm/cvp_vm_msgq.c",
    "msm/eva/vm/cvp_vm_resource.c",
]

_SOC_MODULE_DEPS = [
    "drivers/dma-buf/heaps/qcom_dma_heaps",
    "drivers/firmware/qcom/qcom-scm",
    "drivers/iommu/qcom_iommu_util",
    "drivers/soc/qcom/llcc-qcom",
    "drivers/soc/qcom/mdt_loader",
    "drivers/soc/qcom/mem_buf/mem_buf",
    "drivers/soc/qcom/mem_buf/mem_buf_dev",
    "drivers/virt/gunyah/gh_msgq",
    "drivers/virt/gunyah/gh_rm_drv",
]

def define_kalama_le():
    """Define both kernel variants expected by the Yocto EVA recipe."""
    for variant in ["debug-defconfig", "defconfig"]:
        kernel_target = "kalama-le_" + variant
        kernel_build = "//soc-repo:{}_base_kernel".format(kernel_target)
        # Build MMRM and Synx dependency labels relative to EVA's parent directory.
        # This finds the sibling source packages in both the source workspace and
        # Yocto's unpacked work directory without hardcoding either path.
        module_root = "/".join(native.package_name().split("/")[:-1])
        module_prefix = module_root + "/" if module_root else ""
        mmrm_package = "//" + module_prefix + "mmrm-driver"
        synx_package = "//" + module_prefix + "synx-kernel"

        ddk_module(
            name = kernel_target + "_msm-eva",
            srcs = _EVA_SRCS,
            out = "msm-eva.ko",
            kernel_build = kernel_build,
            deps = [
                ":eva_headers",
                "//soc-repo:all_headers",
            ] + [
                "//soc-repo:{}/{}".format(kernel_target, dep)
                for dep in _SOC_MODULE_DEPS
            ] + [
                mmrm_package + ":" + kernel_target + "_msm-mmrm",
                mmrm_package + ":mmrm_driver_headers",
                synx_package + ":" + kernel_target + "_modules",
                synx_package + ":synx_headers",
            ],
            local_defines = [
                "CONFIG_MSM_MMRM",
                "CONFIG_EVA_KALAMA=1",
                "TARGET_SYNX_ENABLE",
                "CONFIG_MSM_GLOBAL_SYNX",
            ] + select({
                ":eva_le_enabled": ["CONFIG_EVA_LE=1"],
                "//conditions:default": [],
            }),
        )

        kernel_module_group(
            name = kernel_target + "_eva_modules",
            srcs = [":" + kernel_target + "_msm-eva"],
        )

        pkg_files(
            name = kernel_target + "_dist_files",
            srcs = [":" + kernel_target + "_eva_modules"],
            strip_prefix = strip_prefix.files_only(),
            visibility = ["//visibility:private"],
        )

        pkg_install(
            name = kernel_target + "_eva_modules_dist",
            srcs = [":" + kernel_target + "_dist_files"],
            destdir = "out/target/product/{}/dlkm/lib/modules/".format(kernel_target),
        )
