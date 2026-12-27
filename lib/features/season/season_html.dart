/// What the phone adds to the school's artwork before loading it: a policy
/// that lets nothing be fetched or sent, and the three things the artwork may
/// know (theme, motion, kind of account). No personal data.
const String seasonCsp =
    "default-src 'none'; style-src 'unsafe-inline'; "
    "script-src 'unsafe-inline'; img-src data:; font-src data:; "
    // Forms do not fall back to default-src.
    "form-action 'none'";

/// The first [tag] opening that is not inside a comment.
Match? _open(String html, String tag) {
  final re = RegExp(
    '<!--[\\s\\S]*?-->|<$tag(?=[\\s/>])[^>]*>',
    caseSensitive: false,
  );
  for (final m in re.allMatches(html)) {
    if (!m[0]!.startsWith('<!--')) return m;
  }
  return null;
}

String prepareSeasonHtml(
  String html, {
  required bool dark,
  required bool still,
  required String who,
}) {
  // First attribute wins in HTML, so ours go right after the tag name.
  final data =
      ' data-theme="${dark ? 'dark' : 'light'}"'
      ' data-motion="${still ? 'off' : 'full'}" data-who="$who"';
  const meta =
      '<meta http-equiv="Content-Security-Policy" content="$seasonCsp">';
  final doctype = RegExp(
    r'^\s*<!doctype[^>]*>',
    caseSensitive: false,
  ).firstMatch(html);
  final root = _open(html, 'html');
  var out = root == null
      ? html.replaceRange(doctype?.end ?? 0, doctype?.end ?? 0, '<html$data>')
      : html.replaceRange(root.start + 5, root.start + 5, data);
  final head = _open(out, 'head');
  if (head != null) return out.replaceRange(head.end, head.end, meta);
  final after = _open(out, 'html')!.end;
  return out.replaceRange(after, after, '<head>$meta</head>');
}
