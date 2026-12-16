# Todoist Plasmoid

Todoist Plasmoid is a KDE Plasma widget for viewing and completing Todoist tasks from your desktop or panel.

- **Today** shows tasks due today and overdue tasks.
- **Upcoming** shows tasks from today through a configurable number of days.
- Task rows show the project, labels, due date, deadline, and recurrence when available.
- Refresh the list manually or let the widget refresh it automatically.


https://github.com/user-attachments/assets/8d64301e-d1af-44b6-a947-1efd15836a72


## Requirements

- KDE Plasma **6.3 or later** with the `org.kde.plasma.workspace.dbus` QML module.
- KWallet with the `org.kde.kwalletd6` session service available.
- A Todoist account and its personal API token.

## Install from source

Run the following commands in a Plasma session.

```bash
git clone https://github.com/franjsco/todoist-plasmoid.git
cd todoist-plasmoid
kpackagetool6 --type Plasma/Applet --install "$PWD/package"
```

For an existing installation, use `--upgrade` in place of `--install`. Open Plasma's **Add Widgets** menu, find **Todoist Plasmoid**, and add it to your desktop or panel. [KPackage command reference](https://manpages.debian.org/unstable/kpackagetool6/kpackagetool6.1.en.html)

## Connect your account

1. In Todoist on the web, open **Settings → Integrations → Developer** and select **Copy API token**. [Todoist's guide to finding your API token](https://www.todoist.com/help/todoist/integrations/find-your-api-token-Jpzx9IIlB)
2. Open the widget's settings and select **Todoist Account**.
3. Paste the token and select **Verify and save in KWallet**. Unlock KWallet if prompted.

The widget stores the token in KWallet for that widget instance. Use **Disconnect account** to remove the saved token from KWallet.

In **Behavior**, you can choose the startup view, set how many days **Upcoming** covers, and change the refresh interval. The defaults are **Today**, **30 days** including today, and **300 seconds** between automatic refreshes.

## Development

The installable QML and JavaScript package lives in [`package/`](package/). The gettext template and Italian translation live in [`po/`](po/).

To preview changes from the repository root, use `plasmoidviewer` from the Plasma SDK. [KDE widget testing guide](https://develop.kde.org/docs/plasma/widget/testing/)

```bash
plasmoidviewer -a "$PWD/package"
```

The widget uses English source strings and ships with a compiled Italian catalog in `package/`. Installing from source includes this catalog. Plasma uses the English strings when a translation is unavailable. After editing [`po/it.po`](po/it.po), rebuild the catalog with GNU gettext. [KDE widget translation guide](https://develop.kde.org/docs/plasma/widget/translations-i18n/)

```bash
locale_dir=package/contents/locale/it/LC_MESSAGES
mkdir -p "$locale_dir"
msgfmt --check -o "$locale_dir/plasma_applet_dev.franjsco.todoist.mo" po/it.po
```
