# NAM 1.15 for NS-2.35 (Ubuntu 24.04 / Tcl/Tk 8.6 Fix)

A patched **NAM (Network Animator) 1.15** source tree that builds and runs cleanly with **Tcl/Tk 8.6** on modern Ubuntu/Debian systems without modifying system Tcl/Tk or `libtclcl.so`.

### Supported Linux Distributions

- **Verified on:** **Ubuntu 24.04 LTS** (Tcl/Tk 8.6.14, NS-2.35)
- **Compatible with (`./install.sh`):** `apt`-based **Ubuntu / Debian** distributions (e.g., Ubuntu 20.04 / 22.04 / 24.04, Linux Mint, Pop!_OS, Debian 11 / 12+) that provide `tcl8.6-dev`, `tk8.6-dev`, `libotcl1-dev`, and `libtclcl1-dev` in `apt`.
- **Other Linux distributions (Fedora, Arch, etc.):** Not tested directly, and `./install.sh` cannot auto-install dependencies without `apt-get`, so install `tcl` 8.6, `tk` 8.6, `otcl`, `tclcl`, `libX11`, `libXext`, and `zlib` dev packages manually and build with `./install.sh --no-deps` or `./configure && make`.
- **Display requirement:** Requires an active X11/Xwayland session (`$DISPLAY` set), including on WSL (WSLg) or SSH (`ssh -X`).

---

## Installation Guide

### Quick Install (Recommended)

Clone the repository and run the installer script:

```bash
git clone https://github.com/vinish-dev/nam-tcl86-ubuntu-fix.git
cd nam-tcl86-ubuntu-fix
./install.sh
```

What `./install.sh` does:
1. Checks for and installs required Ubuntu/Debian packages via `apt` (`build-essential`, `tcl8.6`, `tcl8.6-dev`, `tk8.6`, `tk8.6-dev`, `libotcl1-dev`, `libtclcl1-dev`, `tclcl`, `libx11-dev`, `libxext-dev`, `zlib1g-dev`).
2. Cleans stale object files and configures the build for your system architecture.
3. Compiles `nam` using all CPU cores.
4. Installs the binary to `/usr/local/bin/nam` (so it takes precedence in `PATH` without overwriting `/usr/bin/nam`).

#### Installer Options

```bash
./install.sh --build-only          # Only compile ./nam locally (no sudo install)
./install.sh --prefix=$HOME/.local # Install to ~/.local/bin/nam (no sudo needed)
./install.sh --no-deps             # Skip apt dependency check/installation
```

### Manual Build & Install

If you prefer to run the steps manually:

1. **Install dependencies (Ubuntu / Debian):**

   ```bash
   sudo apt-get update
   sudo apt-get install -y \
     build-essential \
     tcl8.6 tcl8.6-dev \
     tk8.6 tk8.6-dev \
     libotcl1-dev libtclcl1-dev tclcl \
     libx11-dev libxext-dev zlib1g-dev
   ```

2. **Configure, build, and install:**

   ```bash
   make clean || true
   ./configure \
     --prefix=/usr/local \
     --with-tcl=/usr \
     --with-tk=/usr \
     --with-otcl=/usr \
     --with-tclcl=/usr \
     --with-tcl-ver=8.6 \
     --with-tk-ver=8.6
   make -j"$(nproc)"
   sudo make install
   ```

   Or run directly from the build folder without installing system-wide:

   ```bash
   ./nam path/to/your_trace.nam
   ```

---

## Usage

After generating a trace file with NS-2 (for example `ns lab2.tcl` producing `lab2.nam`):

```bash
nam lab2.nam
```

You can also test with the sample traces bundled in the repository:

```bash
nam tcl/test/test-ptp-1.nam
```

---

## Why This Exists (Technical Fixes)

On Ubuntu 24.04, the packaged `nam` (`1.15-6`) fails immediately at launch (often printing only `nam:` and exiting with code `1`), and compiling upstream NAM 1.15 from source fails with multiple compatibility issues:

1. **Tcl/Tk 8.6 `source -encoding` incompatibility (`Can't find a usable tk.tcl` / `wrong # args: should be "source fileName"`)**
   - `Tcl::init()` in `libtclcl` overrides Tcl's built-in `source` command with a legacy 1-argument procedure (`proc source {fileName} { ... }`), renaming the original command to `source.orig`.
   - Modern Tk 8.6 scripts (`tk.tcl`) invoke `source -encoding utf-8 <file>`, which crashes against the 1-argument TclCL `source` wrapper during `Tk_Init()`.
   - **Fix ([`main.cc`](main.cc)):** After `Tcl::init()` and before `Tk_Init()`, back up the TclCL `source` wrapper and install a varargs compatibility `source {args}` proc that preserves `Import` HTTP URL handling while forwarding file/flag arguments (including `-encoding utf-8`) to `source.orig`.
2. **Removed `Tcl_Interp::result` field in Tcl 8.6**
   - **Fix ([`main.cc`](main.cc), [`tclcl.h`](tclcl.h)):** Use `Tcl_GetStringResult()` and `Tcl_SetResult()` instead of direct `interp->result` access.
3. **C++11+ narrowing errors on XBM bitmaps**
   - **Fix ([`Makefile.in`](Makefile.in)):** Add `-Wno-narrowing` to `CCOPT` so `bitmap/*.xbm` headers compile cleanly with modern `g++`.
4. **Multiarch `zlib` / library detection in `configure`**
   - **Fix ([`configure`](configure)):** Include Debian/Ubuntu multiarch library directories (`/usr/lib/x86_64-linux-gnu`, `/lib/x86_64-linux-gnu`) when searching for `libz`, preventing missing `-lz` linker errors.

---

## Troubleshooting

- **`nam` still runs the broken `/usr/bin/nam` after installing:**
  Your shell may have cached `/usr/bin/nam`. Run:
  ```bash
  hash -r
  which nam
  ```
  It should output `/usr/local/bin/nam` (make sure `/usr/local/bin` is in your `PATH` before `/usr/bin`).

- **`nam: no display name and no $DISPLAY environment variable` or `couldn't connect to display`:**
  NAM requires an active X11/Xwayland display session. If running over SSH, use `ssh -X` / `ssh -Y`; if running on WSL, ensure WSLg or an X server is active.

---

## Tested Environments

| Component | Tested version |
| --- | --- |
| Ubuntu | 24.04 |
| NAM | 1.15 |
| Tcl | 8.6.14 |
| Tk | 8.6.14 |
| NS-2 | 2.35 |
