# True Sandbox Debugger for VS Code

Pause your mod's scripts in VS Code: breakpoints, stepping, variables, and stopping on errors.

1. Install: in VS Code, press **Ctrl+Shift+P**, run **Developer: Install Extension from Location...**, and pick this folder.
2. Start the game with the debugger on. Open the game's folder (the one with `TrueSandbox.exe`), hold **Shift**, right-click an empty spot, choose **Open in Terminal** (or **Open PowerShell window here**), and paste:

   ```powershell
   .\TrueSandbox.exe -- --debug-mods
   ```

3. In VS Code, open your mod's folder and go to **Run and Debug** (**Ctrl+Shift+D**). The first time, press **create a launch.json file** and pick **True Sandbox**: that adds **Attach to True Sandbox**. Start it with the green arrow. It connects to the game on port 21110, only on your own computer.
4. Click left of a line number to set a breakpoint. When the game reaches it, the game pauses and VS Code shows where you are and every variable.

VS Code keeps `launch.json` in your mod's `.vscode` folder. Folders whose names start with a dot stay on your computer: the game never sends them to players, even when you host.

More on the [Debugging](https://truedocs.studioblack.dev/start/debugging/) page.
