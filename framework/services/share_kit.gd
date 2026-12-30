class_name ShareKit
extends RefCounted
## Sharing short texts (level codes) the way each platform expects.
##
## share(): the web build opens the browser's share sheet (navigator.share,
## e.g. on phones) and otherwise writes to the clipboard (navigator.clipboard);
## Android and desktop put the text on the clipboard. The text always goes to
## Godot's own clipboard too, so Paste works inside the app.
## read_clipboard(): the web build asks navigator.clipboard.readText() (the
## browser may ask for permission) and falls back to Godot's clipboard.

## Tests (and platforms without a page) can swap the JavaScript side out.
static var web := OS.has_feature("web")
static var last_shared := ""
static var _keep: Array = []


## Returns "sheet" when the system share sheet was opened, else "copied".
static func share(text: String, title := "") -> String:
	last_shared = text
	DisplayServer.clipboard_set(text)
	if not web or not OS.has_feature("web"):
		return "copied"
	var js := """(function (t, ti) {
	  try {
	    if (navigator.share && (!navigator.canShare || navigator.canShare({ text: t }))) {
	      navigator.share({ title: ti, text: t }).catch(function () {
	        if (navigator.clipboard) navigator.clipboard.writeText(t).catch(function () {});
	      });
	      return 'sheet';
	    }
	    if (navigator.clipboard) navigator.clipboard.writeText(t).catch(function () {});
	  } catch (e) {}
	  return 'copied';
	})(%s, %s)""" % [JSON.stringify(text), JSON.stringify(title)]
	var r = JavaScriptBridge.eval(js, true)
	return "sheet" if str(r) == "sheet" else "copied"


## Calls done(text) with the clipboard contents ("" if nothing readable).
static func read_clipboard(done: Callable) -> void:
	if not web or not OS.has_feature("web"):
		done.call(DisplayServer.clipboard_get())
		return
	JavaScriptBridge.eval("""window.__raReadClipboard = function (cb) {
	  try {
	    if (!navigator.clipboard || !navigator.clipboard.readText) { cb(''); return; }
	    navigator.clipboard.readText().then(function (t) { cb(t || ''); }, function () { cb(''); });
	  } catch (e) { cb(''); }
	};""", true)
	var fired := [false]
	var cb := JavaScriptBridge.create_callback(func(a: Array):
		if fired[0]:
			return
		fired[0] = true
		var t := str(a[0]) if a.size() > 0 and a[0] != null else ""
		done.call(t if t != "" else DisplayServer.clipboard_get()))
	_keep.append(cb)
	while _keep.size() > 4:
		_keep.pop_front()
	JavaScriptBridge.get_interface("window").__raReadClipboard(cb)
