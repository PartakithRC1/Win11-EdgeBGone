# Win11-EdgeBGone 
[![Downloads for 1.0.0](https://img.shields.io/github/downloads/Partakithware/Win11-EdgeBGone/1.0.0/total)](https://github.com/Partakithware/Win11-EdgeBGone/releases/tag/1.0.0)
Force remove Microsoft Edge from Windows 11. 

Extract script from zip file or download raw from here.

Right-click the downloaded .ps1 → Run with PowerShell as Administrator, OR open an admin PowerShell and run:

powershell   
```Set-ExecutionPolicy Bypass -Scope Process -Force; .\Remove-Edge-Force.ps1```

or

```Set-ExecutionPolicy -ExecutionPolicy Unrestricted``` then run ``` .\Remove-Edge-Force.ps1``` then ```Set-ExecutionPolicy -ExecutionPolicy Restricted```

What it does in order:

Step | Action

--1 Kills all Edge/WebView/EdgeUpdate processes

--2 Disables Edge update services

--3 Takes ownership via takeown + icacls, then deletes all Edge folders

--4 Runs the official setup.exe with --force-uninstall

--5 Removes AppX & provisioned packages

--6 Purges registry keys, scheduled tasks, startup entries

--7 Sets Group Policy to block Edge from reinstalling via Windows Update

A few honest warnings:

WebView2 — some apps (Teams, Office, Discord) depend on the WebView2 runtime, not Edge itself. The script targets Edge proper; WebView2 is in a separate path but you can manually delete %ProgramFiles(x86)%\Microsoft\EdgeWebView if you want it gone too.
Windows Updates can restore Edge. The policy block in step 7 fights this, but major feature updates (like a full 24H2 upgrade) may override it.
Taskbar/Start icons — ghost pins may remain; just right-click → Unpin.
