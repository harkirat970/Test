# I2217 Droidspaces kernel candidate
Target: 5.10.246-android12-9-00010-g8ca7f39b1d84-ab14517425; firmware PD2232BF_EX_A_16.3.13.0.W30.

1. Download the pinned repo manifest XML from https://ci.android.com/builds/submitted/14517425/kernel_aarch64/latest (if available), and save as `manifest_14517425.xml`. It must contain the exact project revisions. Do not substitute the current branch head.
2. Create a GitHub repository and commit this directory's contents, including `.github/workflows/kernel.yml`, the shell script and the manifest XML. On a phone use GitHub's web editor (desktop mode if needed), or git in Termux.
3. Open Actions, select the workflow and Run workflow. A successful run should upload a raw Image candidate and reports. GitHub runner storage, quota and source availability may prevent completion; a larger Linux runner or local PC may be needed.
4. This is not a flashable package. Even if symbol checks pass, stock vendor compatibility, signatures, boot image layout, root preservation and rollback still require verification. Never flash generic GKI boot.img over the device boot image.

The workflow and shell syntax were checked locally, but the build itself has not been executed because network access to the kernel sources is unavailable here. Required Droidspaces features only are enabled; optional additions are deliberately omitted.
