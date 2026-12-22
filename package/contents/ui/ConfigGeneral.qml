import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.iconthemes as KIconThemes
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page
    property string cfg_icon
    property alias cfg_fileSearch: fileSearch.checked
    property var cfg_searchFolders: []
    property var cfg_skipFolders: []
    property int cfg_popupW
    property int cfg_popupH
    property string cfg_pins
    // Plasma hands over the defaults too
    property string cfg_iconDefault
    property bool cfg_fileSearchDefault
    property var cfg_searchFoldersDefault
    property var cfg_skipFoldersDefault
    property string cfg_pinsDefault
    property int cfg_popupWDefault
    property int cfg_popupHDefault

    component FolderList: QQC2.TextArea {
        property var lines
        signal edited(var list)
        enabled: fileSearch.checked
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        Layout.minimumHeight: Kirigami.Units.gridUnit * 5
        Component.onCompleted: text = Array.from(lines ?? []).join("\n")
        onTextChanged: if (activeFocus) edited(text.split("\n").map(l => l.trim()).filter(l => l))
    }

    Kirigami.FormLayout {
        QQC2.Button {
            Kirigami.FormData.label: i18n("Button icon:")
            icon.name: page.cfg_icon
            icon.width: Kirigami.Units.iconSizes.large
            icon.height: Kirigami.Units.iconSizes.large
            text: i18n("Choose…")
            onClicked: dialog.open()
            KIconThemes.IconDialog { id: dialog; onIconNameChanged: if (iconName) page.cfg_icon = iconName }
        }
        QQC2.CheckBox { id: fileSearch; Kirigami.FormData.label: i18n("Search:"); text: i18n("Find files by name") }
        FolderList {
            Kirigami.FormData.label: i18n("Folders to search:")
            placeholderText: i18n("One per line, for example ~/Documents.\nEmpty: your home folder.")
            lines: page.cfg_searchFolders
            onEdited: l => page.cfg_searchFolders = l
        }
        FolderList {
            Kirigami.FormData.label: i18n("Folders to skip:")
            placeholderText: i18n("One per line: a name such as Cache,\nor a path such as ~/Games.")
            lines: page.cfg_skipFolders
            onEdited: l => page.cfg_skipFolders = l
        }
        QQC2.Button {
            Kirigami.FormData.label: i18n("Menu size:")
            text: i18n("Reset to default")
            enabled: page.cfg_popupW > 0 || page.cfg_popupH > 0
            onClicked: { page.cfg_popupW = 0; page.cfg_popupH = 0; }
        }
    }
}
