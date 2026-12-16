import AppKit
import StarshipCore
import StarshipFiles
import UniformTypeIdentifiers

/// FM's shortlist files. These are the only files the app writes outside its own folder, and only when asked.
extension AppModel {
    private static var shortlistType: UTType { UTType(filenameExtension: ShortlistFile.fileExtension) ?? .data }

    /// Where to look for FM's shortlists: everywhere FM keeps them, but inside FM only in Sports Interactive's own folder, as
    /// the plugin's own Shortlists tab does, so macOS never asks the player whether FM may look somewhere. Nil is every folder.
    var shortlistRoots: [URL]? { Self.shortlistRoots(insideGame: Self.isInsideGame) }

    static func shortlistRoots(insideGame: Bool, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL]? {
        insideGame ? ShortlistFile.fmFolderRoots(home: home) : nil
    }

    /// "Add ... to shortlist": `PersonMenu.FillShortlists`.
    func shortlistEntries(_ people: [Person], isStaff: Bool) -> [MenuEntry] {
        let lists = ShortlistFile.list(isStaff: isStaff, roots: shortlistRoots)
        var entries = lists.map { entry -> MenuEntry in
            let have = people.filter { $0.hasID && entry.shortlist.uids.contains($0.uid) }.count
            let note = have == people.count ? " - already in it" : have > 0 ? " - \(have) already in it" : ""
            return MenuEntry("\(entry.shortlist.name)  (\(entry.shortlist.uids.count))\(note)", enabled: have < people.count) { [weak self] in
                self?.addToShortlist(people, at: entry.url)
            }
        }
        if lists.isEmpty {
            let hasFolder = ShortlistFile.folder(isStaff: isStaff, roots: shortlistRoots) != nil
            entries.append(MenuEntry(hasFolder ? "(no \(isStaff ? "staff" : "player") shortlists yet)" : "(FM's shortlists folder not found)", enabled: false))
        }
        entries.append(.separator)
        entries.append(MenuEntry("New shortlist...") { [weak self] in self?.newShortlist(people, isStaff: isStaff) })
        return entries
    }

    /// FM's shortlists hold people by their ID, so nobody FM hasn't given one yet can go on one: FM's placeholder for them
    /// would name nobody. Who's left out, as a sentence, or nil.
    static func leftOffShortlists(_ people: [Person]) -> String? {
        let left = people.filter { !$0.hasID }
        guard let first = left.first else { return nil }
        return left.count == 1 ? "Left out \(first.name): FM hasn't given them an ID yet, and a shortlist needs one."
            : "Left out \(left.count) people FM hasn't given an ID yet: a shortlist needs one."
    }

    /// Keeps the previous version as `.bak`.
    func addToShortlist(_ people: [Person], at url: URL) {
        let left = Self.leftOffShortlists(people)
        let people = people.filter(\.hasID)
        if people.isEmpty, let left {
            status = left
            return
        }
        do {
            let (shortlist, added) = try ShortlistFile.add(people.map(\.uid), to: url)
            status = ["Added \(added) to shortlist \"\(shortlist.name)\" (now \(shortlist.uids.count)). In FM: Shortlist > Load it.", left]
                .compactMap { $0 }.joined(separator: " ")
            shortlistsChanged()
            refreshOpenShortlist(url, uids: shortlist.uids)
        } catch {
            Dialogs.inform("FM shortlist", "Couldn't add to the shortlist: \(error.localizedDescription)")
        }
    }

    /// "Remove ... from" the shortlist open on the Shortlists screen. Keeps the previous version as `.bak`.
    func removeFromOpenShortlist(_ people: [Person]) {
        guard let open = openShortlist else { return }
        do {
            let (shortlist, removed) = try ShortlistFile.remove(people.map(\.uid), from: open.url)
            status = "Removed \(removed) from shortlist \"\(shortlist.name)\" (now \(shortlist.uids.count))."
            shortlistsChanged()
            refreshOpenShortlist(open.url, uids: shortlist.uids)
        } catch {
            Dialogs.inform("FM shortlist", "Couldn't remove from the shortlist: \(error.localizedDescription)")
        }
    }

    /// Whether Move to Trash is offered: not inside FM, where macOS could ask the player whether FM may use the Trash.
    var canTrashShortlists: Bool { !Self.isInsideGame }

    /// Moves a shortlist file, and its `.bak`, to the Trash, after asking.
    func trashShortlist(_ entry: ShortlistEntry) {
        guard canTrashShortlists else { return }
        let name = entry.shortlist.name
        let message = "Move the shortlist \"\(name)\" to the Trash? FM won't offer it under Shortlist > Load any more, and if Steam "
            + "Cloud shares FM's files with another computer, it may go from there too. A save you've already loaded it into keeps its "
            + "own copy."
        Dialogs.confirm("FM shortlist", message, yes: "Move to Trash", no: "Cancel") { [weak self] in
            guard let self else { return }
            // Whatever happened, the list on the left is read again, and a shortlist whose file is gone is closed.
            defer {
                if self.openShortlist?.url == entry.url, !FileManager.default.fileExists(atPath: entry.url.path) {
                    self.showShortlist(nil)
                }
                self.shortlistsChanged()
            }
            do {
                try ShortlistFile.trash(entry.url)
            } catch {
                let moved = !FileManager.default.fileExists(atPath: entry.url.path)
                Dialogs.inform("FM shortlist", moved
                    ? "Moved \"\(name)\" to the Trash, but not its backup (\(ShortlistFile.backupURL(for: entry.url).lastPathComponent)): \(error.localizedDescription)"
                    : "Couldn't move the shortlist to the Trash: \(error.localizedDescription)")
                return
            }
            self.status = "Moved shortlist \"\(name)\" to the Trash."
        }
    }

    func newShortlist(_ people: [Person], isStaff: Bool) {
        guard let folder = ShortlistFile.folder(isStaff: isStaff, roots: shortlistRoots) else {
            saveAsShortlist(people, isStaff: isStaff, name: isStaff ? "FM Starship staff" : "FM Starship players")
            return
        }
        let left = Self.leftOffShortlists(people)
        let people = people.filter(\.hasID)
        if people.isEmpty, let left {
            Dialogs.inform("FM shortlist", left)
            return
        }
        Dialogs.ask("New FM shortlist", "Name for the shortlist:", initial: isStaff ? "Staff targets" : "Targets") { [weak self] name in
            guard let self else { return }
            do {
                try ShortlistFile.create(name: name, isStaff: isStaff, uids: people.map(\.uid), in: folder)
                self.status = ["Made shortlist \"\(name)\" with \(people.count). In FM: Shortlist > Load it.", left]
                    .compactMap { $0 }.joined(separator: " ")
                self.shortlistsChanged()
            } catch ShortlistError.alreadyExists(let url) {
                let file = url.deletingPathExtension().lastPathComponent
                Dialogs.confirm("FM shortlist", "There's already a shortlist file called \"\(file)\". Add to it instead?") { [weak self] in
                    self?.addToShortlist(people, at: url)
                }
            } catch {
                Dialogs.inform("FM shortlist", "Couldn't make the shortlist: \(error.localizedDescription)")
            }
        }
    }

    /// `ShortlistFile.SaveDialog`: the save panel, starting in FM's folder.
    func saveAsShortlist(_ people: [Person], isStaff: Bool, name: String) {
        guard !people.isEmpty else {
            Dialogs.inform("FM shortlist", "There's nobody to save - select some rows first.")
            return
        }
        let left = Self.leftOffShortlists(people)
        let people = people.filter(\.hasID)
        if people.isEmpty, let left {
            Dialogs.inform("FM shortlist", left)
            return
        }
        let folder = ShortlistFile.folder(create: true, isStaff: isStaff, roots: shortlistRoots)
        let what = "\(people.count) \(isStaff ? "staff" : "players")"
        let panel = NSSavePanel()
        panel.title = "Save \(what) as an FM shortlist"
        panel.allowedContentTypes = [Self.shortlistType]
        panel.nameFieldStringValue = ShortlistFile.sanitizedFileName(name)
        panel.directoryURL = folder
        Dialogs.present(panel) { [weak self] url in
            let saved = url.deletingPathExtension().lastPathComponent
            do {
                if FileManager.default.fileExists(atPath: url.path) {
                    try Data(contentsOf: url).write(to: ShortlistFile.backupURL(for: url), options: .atomic)
                }
                try ShortlistFile.write(to: url, name: saved, isStaff: isStaff, uids: people.map(\.uid))
            } catch {
                Dialogs.inform("FM shortlist", "Couldn't save the shortlist: \(error.localizedDescription)")
                return
            }
            let inFolder = folder?.standardizedFileURL.path == url.deletingLastPathComponent().standardizedFileURL.path
            let elsewhere = inFolder ? "" : "FM looks for shortlists in:\n\(folder?.path ?? "your FM folder/shortlists")\n\n"
            let how = isStaff ? "Load it from the Staff Shortlist tab (not Shortlists)." : "FM leaves out players who are already at your club."
            Dialogs.inform("FM shortlist", "Saved \"\(saved)\" (\(what)).\n\n\(elsewhere)In FM, use Shortlist > Load. \(how)"
                           + (left.map { "\n\n\($0)" } ?? ""))
            self?.status = "Saved FM shortlist \"\(saved)\" - \(what)."
            self?.shortlistsChanged()
        }
    }

    /// "Save as FM shortlist" from the File menu: the selected rows, or all of them.
    func saveListAsShortlist() {
        let isStaff = listIsStaff
        let rows: [Person] = isStaff ? staff : players
        let people = selection.count > 1 ? selection : rows
        let name = isStaff ? "FM Starship staff" : "FM Starship players"
        guard people.count > 500 else {
            saveAsShortlist(people, isStaff: isStaff, name: name)
            return
        }
        Dialogs.confirm("FM shortlist", "Save all \(people.count.formatted()) rows to one shortlist? (Select rows first to save just those.)") { [weak self] in
            self?.saveAsShortlist(people, isStaff: isStaff, name: name)
        }
    }

    /// Any .fmf file, not just the ones in FM's folders.
    func chooseShortlistFile() {
        let panel = NSOpenPanel()
        panel.title = "Open an FM shortlist"
        panel.allowedContentTypes = [Self.shortlistType]
        panel.directoryURL = ShortlistFile.folder(roots: shortlistRoots)
        Dialogs.present(panel) { [weak self] url in self?.openShortlistFile(url) }
    }

    func openShortlistFile(_ url: URL) {
        do {
            let shortlist = try ShortlistFile.read(url)
            showShortlist(OpenShortlist(url: url, name: shortlist.name, isStaff: shortlist.isStaff, uids: shortlist.uids))
            go(to: .shortlists)
        } catch {
            Dialogs.inform("Open shortlist", "Couldn't open it: \(error.localizedDescription)")
        }
    }
}
