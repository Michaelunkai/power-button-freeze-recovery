# Power Button Freeze Recovery

Two Windows PowerShell 5 scripts for configuring and restoring this machine's power-button freeze-recovery behavior.

## Files

- `configure-power-button-freeze-recovery.ps1`
- `restore-power-button-current-state.ps1`

## What `configure-power-button-freeze-recovery.ps1` does

- Sets the active power plan's physical power-button action to `Shut down`.
- Keeps forced short shutdown disabled.
- Enables `PowerButtonBugcheck=1`.
- Keeps `AutoReboot=1`.
- Optionally enables a kernel dump with `-EnableKernelDump`.

## What `restore-power-button-current-state.ps1` does

- Restores the currently observed state captured during packaging:
  - physical power button action = `Shut down`
  - forced short shutdown = disabled
  - `PowerButtonBugcheck` absent
  - `AutoReboot=1`
  - `CrashDumpEnabled=0`

## Important limitation

Windows does not support the exact requested timing contract of:

- `<=1 second` = normal shutdown
- `3-6 seconds` = safe immediate reboot
- `8 seconds` = firmware power-off

The real supported behavior is approximately:

- short press = graceful shutdown
- around 7 seconds hold = Windows power-button bugcheck path
- very long hold = firmware hard power-off

## Usage

Run elevated in Windows PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File ".\configure-power-button-freeze-recovery.ps1"
powershell -ExecutionPolicy Bypass -File ".\restore-power-button-current-state.ps1"
```

Optional kernel dump mode:

```powershell
powershell -ExecutionPolicy Bypass -File ".\configure-power-button-freeze-recovery.ps1" -EnableKernelDump
```

## Verification performed

- Windows PowerShell parser check passed for both scripts.
- `configure-power-button-freeze-recovery.ps1` was executed and its resulting power-plan and registry state was verified.
- `restore-power-button-current-state.ps1` was executed and the original observed state was verified.
