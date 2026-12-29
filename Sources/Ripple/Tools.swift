import Foundation

enum DeveloperTool: String, CaseIterable {
  case pretty = "Format JSON"
  case compact = "Minify JSON"
  case encode = "Base64 Encode"
  case decode = "Base64 Decode"
  case url = "Encode URL Component"
  case unurl = "Decode URL Component"
  case strip = "Trim Whitespace"
  case lower = "Lowercase"
  case upper = "Uppercase"
  func transform(_ text: String) -> String? {
    switch self {
    case .pretty, .compact:
      guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)),
        let data = try? JSONSerialization.data(
          withJSONObject: object,
          options: self == .pretty
            ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes] : [.withoutEscapingSlashes])
      else { return nil }
      return String(data: data, encoding: .utf8)
    case .encode: return Data(text.utf8).base64EncodedString()
    case .decode:
      return Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap {
        String(data: $0, encoding: .utf8)
      }
    case .url:
      return text.addingPercentEncoding(
        withAllowedCharacters: CharacterSet(
          charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"))
    case .unurl: return text.removingPercentEncoding
    case .strip: return text.trimmingCharacters(in: .whitespacesAndNewlines)
    case .lower: return text.lowercased()
    case .upper: return text.uppercased()
    }
  }
}

enum ClipSearch {
  static func score(_ term: String, _ value: String) -> Int? {
    if value == term { return 0 }
    if value.hasPrefix(term) { return 1 }
    if !term.isEmpty, term.utf8.allSatisfy({ $0 < 128 }), !value.isEmpty {
      // Match an ASCII needle without bridging a potentially large haystack to UTF-16.
      var haystack = value
      var needle = term
      let found = haystack.withUTF8 { bytes in
        needle.withUTF8 { word in
          memmem(bytes.baseAddress!, bytes.count, word.baseAddress!, word.count) != nil
        }
      }
      if found { return 2 }
    } else if value.contains(term) {
      return 2
    }
    guard term.count >= 2, term.count <= 64 else { return nil }
    var index = term.startIndex
    var last = -1
    var gaps = 0
    for (i, c) in value.prefix(512).enumerated() where c == term[index] {
      if last >= 0 { gaps += i - last - 1 }
      last = i
      index = term.index(after: index)
      if index == term.endIndex { return 10 + gaps }
    }
    return nil
  }
  static func match(_ source: [Clip], query: String) -> [Clip] {
    let terms = query.prefix(1024).lowercased().split(whereSeparator: { $0.isWhitespace }).prefix(
      16
    ).map(String.init)
    guard !terms.isEmpty else { return source }
    return source.compactMap { c -> (Clip, Int)? in
      let values = [c.alias, c.title, c.origin].compactMap { $0?.lowercased() }
      var total = 0
      for word in terms {
        guard let best = values.compactMap({ score(word, $0) }).min() else { return nil }
        total += best
      }
      return (c, total)
    }.sorted { $0.1 < $1.1 }.map { $0.0 }
  }
}

/// The LocalAuthentication sheet can still own focus when its reply arrives.
/// Never move focus ourselves or substitute another element.
enum DeliveryFocus: Equatable {
  case wait, ready, cancel
  static func decision(originalApp: Bool, originalField: Bool?, elapsed: Duration) -> Self {
    if elapsed >= .seconds(2) { return .cancel }
    if !originalApp { return .wait }
    if originalField == false { return .cancel }
    if originalField == nil || elapsed < .milliseconds(100) { return .wait }
    return .ready
  }
}
