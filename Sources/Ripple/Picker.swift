import AppKit
import SwiftUI

extension View {
  @ViewBuilder fileprivate func surface(_ radius: CGFloat) -> some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    if #available(macOS 26, *) {
      self.background {
        shape.fill(.black.opacity(0.27))
          .glassEffect(.regular.tint(.black.opacity(0.24)), in: shape)
      }
    } else {
      self.background(.ultraThinMaterial, in: shape)
        .background(.black.opacity(0.42), in: shape)
        .overlay(shape.strokeBorder(.white.opacity(0.16)))
    }
  }
}

struct ClipPreview: View {
  let clip: Clip
  @State private var image: NSImage?
  var body: some View {
    Group {
      if clip.isImage {
        if let p = image ?? clip.preview {
          Image(nsImage: p).resizable().scaledToFit().frame(
            maxWidth: .infinity, maxHeight: .infinity)
        } else {
          ProgressView()
        }
      } else {
        ScrollView {
          Text(verbatim: String(clip.title.prefix(64000)))
            .font(.system(size: 15, weight: .medium, design: clip.code ? .monospaced : .default))
            .lineSpacing(5).frame(maxWidth: .infinity, alignment: .leading)
          if clip.title.count > 64000 {
            Text("Preview limited to 64,000 characters").foregroundStyle(.secondary)
          }
        }
      }
    }.padding(.horizontal, 20).padding(.vertical, 12)
      .task(id: clip.id) {
        guard clip.isImage else { return }
        let url = clip.file
        let data = clip.data
        let decoded = await Task.detached(priority: .userInitiated) {
          let source =
            url.flatMap { CGImageSourceCreateWithURL($0 as CFURL, nil) }
            ?? data.flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
          return thumbnail(source, size: 1440)
        }.value
        if !Task.isCancelled { image = decoded }
      }
  }
}

struct PickerView: View {
  @ObservedObject var h: History
  var choose: (Clip, Bool, Bool) -> Void
  var resize: (CGFloat) -> Void
  @FocusState var focused: Bool
  @State var hover: String?
  @State var shown = false
  @State var listed = false
  @Namespace var motion
  @Environment(\.accessibilityReduceMotion) var reduced
  static func height(_ count: Int, _ expanded: Bool) -> CGFloat {
    78 + 92 + (expanded ? 334 : count == 0 ? 90 : CGFloat(min(count, 6)) * 54)
  }
  func age(_ d: Date) -> String {
    let s = Int(-d.timeIntervalSinceNow)
    if s < 60 { return "now" }
    if s < 3600 { return "\(s/60)m" }
    if s < 86400 { return "\(s/3600)h" }
    return d.formatted(.dateTime.month().day())
  }
  func row(_ c: Clip, _ i: Int) -> some View {
    let active = i == h.selection
    let code = c.code
    let line = String(c.label.prefix(220)).trimmingCharacters(in: .whitespacesAndNewlines)
      .replacingOccurrences(of: "\n", with: code ? "  ↵  " : " ")
    return HStack(spacing: 12) {
      Group {
        if let p = c.preview {
          Image(nsImage: p).resizable().scaledToFill().frame(width: 36, height: 36).clipShape(
            RoundedRectangle(cornerRadius: 8))
        } else {
          Image(systemName: code ? SectionKind.code.icon : c.symbol).font(
            .system(size: 16, weight: .semibold)
          )
          .foregroundStyle(.white.opacity(active ? 1 : 0.74))
          .frame(width: 34, height: 34).background(
            .white.opacity(0.075), in: RoundedRectangle(cornerRadius: 9))
        }
      }.frame(width: 36)
      VStack(alignment: .leading, spacing: 3) {
        Text(verbatim: line).font(
          code
            ? .system(size: 14, weight: .semibold, design: .monospaced)
            : .system(size: 15, weight: .semibold)
        )
        .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
        Text(
          c.origin + "  ·  " + age(c.date)
            + (c.pinKind == .permanent ? "  ·  Permanent" : c.pinned ? "  ·  Temporary" : "")
            + (c.rich != nil ? "  ·  Formatted" : "")
        ).font(
          .system(size: 11.5, weight: .medium)
        ).foregroundStyle(.white.opacity(0.58)).lineLimit(1)
      }
      if let n = c.slot {
        Text(h.shortcuts.contains(n) ? "⌃\(n)" : "#\(n)").font(
          .system(size: 12, weight: .semibold, design: .monospaced)
        ).foregroundStyle(.secondary)
      } else if c.file == nil && (active || c.pinned || hover == c.id) {
        Button {
          h.pin(c)
        } label: {
          Image(systemName: c.pinned ? "pin.fill" : "pin").foregroundStyle(
            .white.opacity(c.pinned ? 1 : 0.55)
          ).frame(width: 23, height: 30)
        }.buttonStyle(.plain).help("Temporary pin or unpin  ⌘P • Right-click for both pin types")
      }
      Text(i < 9 ? "⌘\(i+1)" : "").font(.system(size: 12, weight: .medium, design: .monospaced))
        .frame(width: 25).foregroundStyle(.white.opacity(active ? 0.8 : 0.4))
    }.padding(.horizontal, 14).frame(height: 52)
      .background(
        RoundedRectangle(cornerRadius: 13).fill(
          .white.opacity(active ? 0.145 : hover == c.id ? 0.06 : 0))
      )
      .contentShape(Rectangle()).onHover { inside in hover = inside ? c.id : nil }
      .onTapGesture { choose(c, false, false) }
      .contextMenu {
        if c.file == nil { Button("Rename…    ⌘R") { h.beginRename(c) } }
        if c.slot != nil {
          Button(
            h.pinsUnlocked && h.slots.first(where: { $0.id == c.id })?.image == false
              ? "Paste" : "Paste with Touch ID"
          ) { choose(c, false, false) }
          Divider()
          Button("Delete Permanent Pin", role: .destructive) {
            h.pending = .init(id: c.id, deleting: true)
          }
        } else {
          Button("Preview") {
            h.selection = i
            h.expanded = true
          }
          Button("Copy") { choose(c, true, false) }
          if !c.isImage {
            Menu("Developer Tools • Copy Result") {
              ForEach(DeveloperTool.allCases, id: \.self) { tool in
                Button(tool.rawValue) {
                  if let output = h.toolOutput(tool, for: c) { choose(output, true, true) }
                }
              }
            }
          }
          if c.isImage {
            Button("Copy Text from Image") {
              h.selection = i
              h.recognize(c) { choose($0, true, true) }
            }
          }
          if c.rich != nil {
            Button(h.ready ? "Paste Plain Text" : "Copy Plain Text") { choose(c, false, true) }
          }
          Divider()
          Button("Temporary Pin") { h.setPin(c, .temporary) }.disabled(c.pinKind == .temporary)
          Button("Permanent Pin…") { h.pending = .init(id: c.id, deleting: false) }.disabled(
            c.pinKind == .permanent)
          if c.file == nil {
            if c.pinned { Button("Unpin") { h.setPin(c, .none) } }
            Divider()
            Button("Remove from History") { h.remove(c) }
          }
        }
      }
  }
  var search: some View {
    HStack(spacing: 14) {
      Image(systemName: "magnifyingglass").font(.system(size: 22, weight: .medium)).foregroundStyle(
        .white.opacity(0.78))
      TextField(
        "", text: h.editing == nil ? $h.query : $h.draft,
        prompt: Text(h.editing == nil ? "Search clipboard" : "Non-sensitive name").foregroundColor(
          .white.opacity(0.55))
      ).autocorrectionDisabled().textFieldStyle(.plain).font(.system(size: 24, weight: .semibold))
        .focused($focused)
        .onChange(of: h.query) { _, _ in
          h.selection = 0
          h.expanded = false
        }.accessibilityLabel("Search clipboard")
      if h.editing != nil {
        Button("Cancel") {
          h.editing = nil
          h.draft = ""
        }
        Button("Save") { h.finishRename() }.buttonStyle(.borderedProminent)
      } else {
        Button {
          h.setPrivacy(!h.privacyOn)
          focused = true
        } label: {
          HStack(spacing: 5) {
            Image(systemName: h.privacyOn ? "checkmark.shield" : "exclamationmark.shield.fill")
            Text(h.privacyOn ? "Privacy on" : "Privacy off")
          }.font(.system(size: 12, weight: .semibold))
            .foregroundStyle(h.privacyOn ? Color.white.opacity(0.76) : Color.orange)
            .padding(.horizontal, 10).frame(height: 28).background(
              .white.opacity(0.08), in: Capsule())
        }.buttonStyle(.plain).help(
          h.privacyOn
            ? "On • Skip likely secrets. Click to allow sensitive text \(h.privacyDescription)."
            : "Off • Sensitive text may enter history. Click to restore filtering now."
        )
        .contextMenu {
          ForEach(History.durations, id: \.self) { minutes in
            Button(
              (h.privacyMinutes == minutes ? "✓ " : "")
                + (minutes == 0
                  ? "Never auto-restore" : "Restore after " + History.durationLabel(minutes))
            ) { h.setPrivacyMinutes(minutes) }
          }
        }
        if !h.query.isEmpty {
          Button {
            h.query = ""
            focused = true
          } label: {
            Image(systemName: "xmark.circle.fill").font(.title3)
          }.buttonStyle(.plain)
        } else {
          Image(systemName: "clipboard").font(.system(size: 19, weight: .medium)).foregroundStyle(
            .white.opacity(0.5))
        }
      }
    }.padding(.horizontal, 24).frame(height: 68).surface(34)
  }
  func tabs(_ n: Int) -> some View {
    HStack(spacing: 2) {
      ForEach(SectionKind.allCases, id: \.self) { t in
        Button {
          h.switchTo(t)
          focused = true
        } label: {
          Text(t.rawValue).font(.system(size: 12.5, weight: .semibold)).padding(.horizontal, 11)
            .frame(height: 26)
            .foregroundStyle(.white.opacity(h.tab == t ? 1 : 0.64))
            .background {
              if h.tab == t {
                Capsule().fill(.white.opacity(0.15)).matchedGeometryEffect(id: "filter", in: motion)
              }
            }
            .contentShape(Capsule())
        }.buttonStyle(.plain)
      }
      Spacer()
      Text("\(n)").font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(
        .secondary
      ).padding(.trailing, 10)
    }.animation(reduced ? nil : .easeOut(duration: 0.16), value: h.tab).padding(.horizontal, 12)
      .frame(height: 48)
  }
  @ViewBuilder func content(_ rows: [Clip]) -> some View {
    if rows.isEmpty {
      Text(
        !h.query.isEmpty
          ? "No matches"
          : h.tab == .shots
            ? (h.loading ? "Loading screenshots…" : "No recent screenshots")
            : h.tab == .pins
              ? "Press ⌘P to pin a clip"
              : h.tab == .images
                ? "Press ⌘S to save a clipboard image"
                : h.tab == .code
                  ? "Saved code and commands appear here"
                  : (h.automatic
                    ? "Copy text to see it here" : "Press ⌘S to save the current clipboard")
      ).font(.headline).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
    } else if h.expanded, let c = h.current {
      ClipPreview(clip: c).id(c.id)
    } else {
      ScrollViewReader { proxy in
        ScrollView {
          LazyVStack(spacing: 2) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { i, c in row(c, i).id(i) }
          }.padding(.horizontal, 10)
        }.onChange(of: h.selection) { _, i in
          withAnimation(reduced ? nil : .easeOut(duration: 0.1)) { proxy.scrollTo(i) }
        }
        .onChange(of: h.query) { _, _ in proxy.scrollTo(0, anchor: .top) }
        .onAppear { proxy.scrollTo(h.selection) }
        .id(h.tab)
      }
    }
  }
  var footer: some View {
    HStack(spacing: 17) {
      if let request = h.pending {
        Text(
          request.deleting
            ? "Delete this permanent pin? This cannot be undone."
            : "Changing fingerprints or Macs can lock you out. Keep a backup."
        ).font(.system(size: 11)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        Spacer()
        Button("Cancel") { h.pending = nil }.buttonStyle(.plain)
        Button(request.deleting ? "Delete" : "Save Pin") { h.confirmAction() }.buttonStyle(
          .borderedProminent
        ).tint(request.deleting ? Color.red : Color.blue)
      } else if h.editing != nil {
        Text("↩  Save name     esc  Cancel     •     Names are visible in search")
      } else if !h.message.isEmpty {
        Text(h.message).lineLimit(1)
      } else if let c = h.current, c.slot != nil {
        let open = h.pinsUnlocked && h.slots.first(where: { $0.id == c.id })?.image == false
        if open {
          Button {
            h.lockPins()
          } label: {
            Label("Lock pins now", systemImage: "lock.open.fill")
          }.buttonStyle(.plain).foregroundStyle(.orange)
        } else {
          Label("Locked", systemImage: "lock.fill")
        }
        Spacer()
        Button("⌘R  Rename") { h.beginRename(c) }.buttonStyle(.plain)
        Button(open ? "↩  Paste" : "↩  Paste with Touch ID") { choose(c, false, false) }
          .buttonStyle(.plain)
          .foregroundStyle(.white)
      } else {
        Text(h.automatic ? "Auto • Text" : "Manual • ⌘S Save").help(
          "⌘S saves text or an image. ⇧⌘S also keeps supported formatting.")
        Button(h.expanded ? "esc  Back" : "⌘Y  Preview") {
          if h.current != nil { h.expanded.toggle() }
        }.buttonStyle(.plain)
        Spacer()
        if let c = h.current {
          if c.isImage {
            Button("⇧⌘C  Copy text") { h.recognize(c) { choose($0, true, true) } }.buttonStyle(
              .plain)
          }
          if c.rich != nil {
            Button("⇧↩  Plain text") { choose(c, false, true) }.buttonStyle(.plain)
          }
          if h.ready { Button("⌘C  Copy") { choose(c, true, false) }.buttonStyle(.plain) }
          Button(h.ready ? "↩  Paste" : "↩  Copy") { choose(c, false, false) }.buttonStyle(.plain)
            .foregroundStyle(.white)
        }
      }
    }.font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.65)).padding(
      .horizontal, 23
    ).frame(height: 44)
  }
  var body: some View {
    let rows = h.rows
    let height = Self.height(rows.count, h.expanded)
    return VStack(spacing: 10) {
      search.disabled(h.pending != nil).opacity(shown ? 1 : 0).scaleEffect(shown ? 1 : 0.975)
      VStack(spacing: 0) {
        tabs(rows.count).disabled(h.pending != nil)
        content(rows).disabled(h.pending != nil).frame(height: height - 170)
        footer
      }.disabled(h.editing != nil).surface(24).opacity(listed ? 1 : 0)
        .scaleEffect(x: listed ? 1 : 0.985, y: listed ? 1 : 0.91, anchor: .top)
        .offset(y: listed ? 0 : -6)
    }.frame(width: 636, height: height, alignment: .top)
      .environment(\.colorScheme, .dark)
      .onChange(of: height) { _, value in resize(value) }
      .onAppear {
        focused = true
        withAnimation(reduced ? nil : .easeOut(duration: 0.13)) { shown = true }
        withAnimation(reduced ? nil : .spring(duration: 0.245, bounce: 0.04).delay(0.045)) {
          listed = true
        }
      }
      .onChange(of: h.editing) { _, _ in focused = true }
      .onChange(of: h.closing) { _, closing in
        withAnimation(reduced ? nil : .easeIn(duration: 0.115)) {
          listed = !closing
          shown = !closing
        }
      }
  }
}
