<p align = "center" draggable="false" ><img src="https://github.com/AI-Maker-Space/LLM-Dev-101/assets/37101144/d1343317-fa2f-41e1-8af1-1dbb18399719" 
     width="200px"
     height="auto" alt=""/>
</p>


## <h1 align="center" id="heading">👋 Interactive Dev Environment (IDE) for AI Engineers </h1>

<p align="center">
  <img src="images/ai_engineer_at_workstation.jpg" alt="AI Engineer Setting Up Dev Env" width="350" />
</p>

### <h3 align="center"> Getting Started 🏗️ Building, 🚢 Shipping, and 🚀 Sharing Production LLM Applications!!

🛣️ Welcome to the beginning of your journey to become an AI Engineer! 

This environment setup prepares your machine for AI Makerspace courses and bootcamps as well as for projects such as The AI Engineer Challenge. They expect:

- Python compatible with `>=3.12,<3.15`; the challenge currently pins Python `3.14`
- `uv` for Python version, virtual environment, and dependency management
- Git and GitHub authentication for forking, cloning, committing, and pushing
- Node.js 24 and `npm` for frontend tooling and Vercel deployment
- OpenAI or Anthropic API keys, stored in each project’s `.env` file
- [Visual Studio Code](https://github.com/microsoft/vscode) and/or [Claude Code](https://claude.com/download) from any console, as the officially supported development tools

Note: If you prefer Cursor, Codex, or another tool, then you'll be on your own in terms of debugging, but they can use the same base setup.


### 🖥️ Operating Systems Supported
* Windows
* Linux (Debian/Ubuntu)
* macOS Intel (projects that need a current PyTorch won't work: it no longer supports Intel Macs)
* macOS Apple Silicon

<p></p>

## How To Get Started

There are two installation options:

1. **One-click install** — follow the guided setup below. This is the recommended path for most users.
2. **Step-by-step DIY install** — if you prefer to install and verify each tool manually, follow the [step-by-step setup guide](details/README.md).

You will be using only one application throughout the entire setup and AI Makerspace courses – **VS Code**. First, install VS Code as you would any other application. Once installed, all future commands will be entered into the terminal *within* VS Code; therefore, the process will be identical on both Macs and Windows. It should take approximately 15 minutes to complete the installation (a Mac that still needs Apple's developer tools can take 5–15 minutes longer).

At any point during the course, you can re-run the **One-click install** setup; however, anything that has already been completed will be skipped.

## 1. Install VS Code

Download VS Code from **[code.visualstudio.com/download](https://code.visualstudio.com/download)**.

### Mac
1. Open the downloaded file. You will now have **Visual Studio Code**.
2. Move **Visual Studio Code** into your **Applications** folder. This is important: if you run VS Code from your Downloads folder, you will not receive updates and the `code` command will not function correctly.
3. Open VS Code from your Applications folder. If macOS asks you if you wish to open an application downloaded from the internet, select **Open**.

### Windows
1. Run the installer and accept all default settings. Ensure that the option to **Add to PATH** remains checked (it is checked by default).
2. On the final screen, leave the option to **Launch Visual Studio Code** checked and click **Finish**.

### Linux:
Use either the `.deb` (Ubuntu, Debian) or `.rpm` (Fedora) download options.

## 2. Open Terminal Within VS Code

In the top menu bar, select **Terminal → New Terminal**. A panel will appear at the bottom of the window.

To determine which command to use in the following step, examine the beginning of the line in that panel:

| If you see...                                            | You are on... | Use...                    |
|----------------------------------------------------------|---------------|---------------------------|
| A line beginning with `PS`, such as `PS C:\Users\ana>`   | Windows       | The **Windows** command   |
| A line ending with `%` or `$`, such as `ana@MacBook ~ %` | Mac/Linux     | The **Mac/Linux** command |

> **Windows:** If the panel displays `bash` instead of `PS`, click the small arrow next to the **+** symbol at the top right of the panel and select **PowerShell**.

## 3. Run Setup

Copy the appropriate command for your operating system and paste it into the terminal (**Cmd+V** on Mac, **Ctrl+V** on Windows). Press **Enter**.

### Mac/Linux
```bash
mkdir -p ~/ai-eng && curl -fsSL https://raw.githubusercontent.com/AI-Maker-Space/Interactive-Dev-Environment-for-AI-Engineers/main/setup.sh -o ~/ai-eng/setup.sh && bash ~/ai-eng/setup.sh
```

### Windows
```powershell
mkdir -Force $HOME\ai-eng | Out-Null; irm https://raw.githubusercontent.com/AI-Maker-Space/Interactive-Dev-Environment-for-AI-Engineers/main/setup.ps1 -OutFile $HOME\ai-eng\setup.ps1; powershell -ExecutionPolicy Bypass -File $HOME\ai-eng\setup.ps1
```

The setup script will go through each tool used in this course one by one. For each tool, it will check if you already have it installed and will only install or fix it if necessary:

| Tool                     | Purpose                                                                                                                                                          |
|--------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Git                      | Saves versions of your work and communicates with GitHub. On a Mac, it comes with Apple's developer tools                                                        |
| uv and Python            | Runs Python and installs each project's packages. Any version of Python from 3.12 to 3.14 that you currently have is acceptable; otherwise, it will install 3.14 |
| Node.js 24               | Runs JavaScript tools and web front ends. The setup downloads a copy into `ai-eng/node`                                                                          |
| Claude Code              | Your AI coding assistant in the terminal                                                                                                                         |
| VS Code's `code` command | Opens a directory in VS Code from the terminal                                                                                                                   |
| VS Code extensions       | **Python** and **Jupyter**, both from Microsoft. Course notebooks need them                                                                                      |

The tools the setup script installs go into a directory named **`ai-eng`** in your home directory, so they aren't scattered across your computer. There are a few exceptions: Claude Code's own installer always uses `~/.local/bin`, and anything that comes from your system's installer stays where the system puts it (Git through the Git for Windows installer, Apple's developer tools on a Mac, or the package manager on Linux). Tools you already have installed will not be installed again, unless they are too old for the course. In that case your own copy stays where it is, and the course's copy goes into `ai-eng`.

The `ai-eng` directory is only for tools. Keep your projects somewhere else, for example in a directory named `projects` in your home directory, and not in one that OneDrive or iCloud syncs.

On Windows, the setup also lets PowerShell run scripts from your own computer (the `RemoteSigned` policy, for your user only). `npm`, `env.ps1` and a Python project's `.venv` activation all need this.

During the setup process, you may be asked several questions:

* **Windows:** If Git isn't installed yet, Windows asks for permission to install it: click **Yes**.
* **Mac:** If Git isn't installed yet, a window asks to install Apple's developer tools: click **Install**, then **Agree**. The setup waits while it finishes (5–15 minutes).
* **Mac:** Do you want Homebrew? This is optional: press **Enter** to skip.
* **Linux:** Your computer password to install system packages. It won't show as you type.
* **Everyone:** If you already have an older Node.js, should new terminals use the course's version instead? Press **Enter** for yes.
* **Everyone:** What is your name and email address for Git?
* **Everyone:** Would you like to add your computer's key to GitHub? The setup script will copy the key and open the correct GitHub page for you.

Each line of output produced by the setup script will indicate one of the following:

| Output   | Indication                                                                                                 |
|----------|------------------------------------------------------------------------------------------------------------|
| `[ OK ]` | Tool is already installed and working; no action needed                                                    |
| `[DONE]` | Tool was just installed or fixed                                                                           |
| `[ -- ]` | Tool is optional and was skipped; this is acceptable                                                       |
| `[WARN]` | Tool is installed and working; however, there is an issue worth reviewing. Refer to the `->` hint below it |
| `[FAIL]` | Tool requires fixing; refer to the `->` hint below it                                                      |

## 4. Restart VS Code

Quit VS Code completely: on a Mac, press **Cmd+Q**; on Windows and Linux, close every VS Code window. Then open it again and select **Terminal → New Terminal**.

From then on, every new terminal has the tools, and so do your notebooks. The setup script does this by adding one line to your shell profile (Mac/Linux) or its directories to your user `PATH` (Windows). If your terminals already found every tool, it changes nothing.

If a command such as `uv`, `node` or `claude` still results in an error message stating *not found*, continue with Step 5: it tells you what to do.

<details>
<summary>Would you rather load the tools yourself, one terminal at a time?</summary>

Run the setup script once more with the option below. It also takes back the changes described above.

**Mac/Linux**
```bash
bash ~/ai-eng/setup.sh --no-auto-load
```

**Windows**
```powershell
powershell -ExecutionPolicy Bypass -File $HOME\ai-eng\setup.ps1 -NoAutoLoad
```

Then load the tools in each terminal where you want them. Closing the terminal unloads them again.

**Mac/Linux**
```bash
source ~/ai-eng/env.sh
```

**Windows**
```powershell
. $HOME\ai-eng\env.ps1
```

Use the same option whenever you run the setup script again.

</details>

## 5. Verify Everything Works Correctly

To verify that everything is working correctly, run the setup script again using **check**. This will only verify that everything is correct and will not make any changes:

### Mac/Linux
```bash
bash ~/ai-eng/setup.sh --check
```

### Windows
```powershell
powershell -ExecutionPolicy Bypass -File $HOME\ai-eng\setup.ps1 -Check
```

Ideally, you want to see **All good**. If you see anything else:

* **Most issues:** Run the setup script again without `--check`. It is safe to repeat this process: it will skip what has been completed and attempt what remains.
* **A hint indicates to quit VS Code or open a new terminal:** Do that, then run the check again.
* **Still experiencing issues?** the setup script will copy a report to your clipboard. Paste this report into the course help channel. Additionally, a copy of this report is saved in `ai-eng/setup-report.txt`, with complete details in `ai-eng/setup.log`.

## Using PyCharm Or Another JetBrains IDE Instead

All aspects of this process are identical regardless of whether you use PyCharm or another JetBrains IDE since JetBrains IDEs also include a built-in terminal. Only Step 2 differs: open the terminal using **View → Tool Windows → Terminal** (or **Alt+F12**, **⌥F12** on Mac).

The setup script detects when it runs within a JetBrains IDE; therefore, it will not indicate that VS Code is missing.

All later guides provided in this course illustrate screens from VS Code. JetBrains IDEs have their own equivalents for notebooks and Claude Code.

## 🔒 Recommended: Turn Off VS Code Telemetry

By default, VS Code sends Microsoft usage data and crash reports. We recommend turning this off. If you'd rather keep it on, you can skip this section — nothing else depends on it.

**Via the Settings UI**

1. Open Settings: **Code → Settings → Settings** on a Mac (**File → Preferences → Settings** on Windows/Linux), or press **Cmd+,** / **Ctrl+,**.
2. Search for `telemetry`.
3. Set **Telemetry: Telemetry Level** to `off`.

**Or edit `settings.json` directly** — open the Command Palette (**Cmd+Shift+P** / **Ctrl+Shift+P**), run **Preferences: Open User Settings (JSON)**, and add:

```json
"telemetry.telemetryLevel": "off"
```

The `telemetry.telemetryLevel` setting accepts:

| Value     | What is sent                                      |
|-----------|---------------------------------------------------|
| `all`     | Crash reports, error telemetry, and usage data    |
| `error`   | Crash reports and error telemetry (no usage data) |
| `crash`   | Only crash reports                                 |
| `off`     | Nothing — all telemetry is silenced               |

A couple of things to know:

- `off` stops telemetry going forward; data may already have been collected before you changed the setting.
- This setting does **not** control extensions — they may collect their own usage data. Check each extension's documentation for how to disable its telemetry.

See the official [VS Code telemetry documentation](https://code.visualstudio.com/docs/configure/telemetry) for full details.

## 🐳 Optional: Docker For Containerizing Your Application

Docker is **not** required for the course and is **not** installed by the setup script. You only need it if you want to *containerize* your application — package it together with its dependencies so it runs the same way on any machine or cloud host.

If and when you reach that point:

1. Install **[Docker Desktop](https://www.docker.com/products/docker-desktop/)** (Mac and Windows) or **[Docker Engine](https://docs.docker.com/engine/install/)** (Linux). On Windows, Docker Desktop uses WSL 2; accept the prompt to enable it if asked.
2. Quit and reopen VS Code so the new `docker` command is on your `PATH`.
3. Verify the installation from a terminal:

   ```bash
   docker --version
   docker run --rm hello-world
   ```

   The first command prints a version; the second downloads a tiny test image and prints a *"Hello from Docker!"* message.

From there, add a `Dockerfile` to your project to describe how it should be built and run. See Docker's [getting started guide](https://docs.docker.com/get-started/) for a walkthrough.

## Build Your First LLM Application

Now that you've completed your IDE set-up, head on over to the [The-AI-Engineer-Challenge](https://github.com/AI-Maker-Space/The-AI-Engineer-Challenge) repository to build your first LLM application!