adb kill-server && adb start-server

adb pair 192.168.29.12:40951 -> SEE THIS PORT INSIDE PAIRING CODE DIALOG

adb connect 192.168.29.12:37915 -> THIS PORT IS IN WIRELESS DEBUGGING SCREEN

---

Good news: You do NOT have to do the adb pair step ever again (unless you manually "Forget" your Mac in the settings). Your Mac is now permanently authorized.

What you WILL have to do in the future:
If you leave your Wi-Fi network, restart your phone, or turn Wireless Debugging off and on, it will disconnect.

To reconnect, you only need one command:


adb connect 192.168.29.12:PORT
⚠️ Important Note: The PORT number changes every time you turn Wireless Debugging off and on. You will just need to open the Wireless Debugging screen, check the "IP address & Port", and run that single adb connect command with the new port.

---

Here is exactly how to use the two different ports:

**1. The PAIRING Port (Use this FIRST)**
* **Where to find it:** Tap **"Pair device with pairing code"** on your phone. A popup will appear.
* **What it looks like:** `192.168.29.12:42625` (inside the popup)
* **When to use it:** Use this port with the `adb pair` command.
* **Command:** 
  ```bash
  adb pair 192.168.29.12:42625
  ```
*(It will ask for the 6-digit code shown in that same popup).*

---

**2. The CONNECTION Port (Use this SECOND)**
* **Where to find it:** Close the pairing popup. Look at the **main Wireless debugging screen**, under the text "IP address & Port".
* **What it looks like:** `192.168.29.12:35109` (Notice the port number is different than the pairing one).
* **When to use it:** Use this port with the `adb connect` command AFTER you have successfully paired.
* **Command:**
  ```bash
  adb connect 192.168.29.12:35109
  ```

Once you do the `adb connect` with that second port, your device is ready and will show up in Flutter!