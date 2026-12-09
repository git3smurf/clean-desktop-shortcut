# Clean Desktop Shortcut Creator (Windows)

<img src="icon.png" width="96" alt="Clean Desktop Shortcut Icon" />
Create clean, badge-free Windows desktop shortcuts for any website or self-hosted web app—directly from your browser in one click or via a standalone script.

Created by **[git3smurf](https://github.com/git3smurf)**

## Why this tool?
<img width="329" height="225" alt="clean desktop shortcut creator" src="https://github.com/user-attachments/assets/b52abdd2-48c1-448a-8bec-7516458e3e5a" />

When you use Google Chrome's built-in *"Create shortcut"* feature, Chrome permanently stamps a small Chrome logo badge onto the bottom-right corner of the icon. 

This hybrid Batch/PowerShell tool bypasses that limitation completely:
* **No Browser Badges:** Fetches the original high-resolution icon directly from the target website and wraps it into a crisp, transparent 32-bit `.ico` file.
* **SVG Support Included:** Automatically detects `.svg` favicons (common on self-hosted dashboards like Proxmox) and renders them cleanly to PNG using built-in headless Microsoft Edge.
* **1-Click Browser Bookmarklet:** Trigger the script directly from your Chrome, Edge, or Firefox bookmarks bar—automatically passing the active tab's URL and page title.
* **Multi-Browser Choice:** Choose whether each shortcut opens in **Chrome**, **Firefox**, or **Edge**.
* **Zero Dependencies & No Admin Required:** Uses native Windows components and stores icons neatly in `%LOCALAPPDATA%\CleanShortcuts\Icons`.

## Installation & Setup

### 1. Download & Initialize
1. Download `Create-CleanShortcut.bat` and place it in a permanent folder (e.g., `%LOCALAPPDATA%\CleanShortcuts\`).
2. **Double-click `Create-CleanShortcut.bat` once** to register the custom `snelkoppeling://` URL protocol in your Windows user registry (no administrator rights needed) and automatically create a styled **Clean Desktop Shortcut** icon on your desktop.

### 2. Add the 1-Click Browser Button (Optional)
1. Show your bookmarks bar in Chrome/Edge (`Ctrl + Shift + B`).
2. Right-click the bookmarks bar and select **Add page...**
3. Enter a name (e.g., `+ Desktop Shortcut`) and paste the following into the **URL** field:
   ```javascript
   javascript:location.href='snelkoppeling://'+encodeURIComponent(location.origin+'|'+document.title.replace(/[\\/:*?"<>|]/g,''));
   ```
4. Click **Save**.

## Usage
* **From your browser:** Navigate to any website or homelab service, click your **+ Desktop Shortcut** bookmarklet, confirm the prompt, and press **Enter** to accept the page title (or type a custom name).
* **Standalone:** Run `Create-CleanShortcut.bat` directly and enter any URL (e.g., `github.com`).

*(Tip for homelab users: You can optionally set `$DefaultDomain = "yourdomain.com"` at the top of the PowerShell section in the `.bat` file to create shortcuts by typing only the subdomain name.)*
