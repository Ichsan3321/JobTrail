import 'dart:js_interop';

@JS('window.addEventListener')
external void _addEventListener(String type, JSFunction listener);

@JS('window.removeEventListener')
external void _removeEventListener(String type, JSFunction listener);

extension type _BeforeUnloadEvent(JSObject _) implements JSObject {
  external void preventDefault();
  external set returnValue(String value);
}

void Function() watchDocumentUnload(bool Function() shouldWarn) {
  final listener = ((_BeforeUnloadEvent event) {
    if (!shouldWarn()) return;
    event.preventDefault();
    event.returnValue = 'unsaved changes';
  }).toJS;
  _addEventListener('beforeunload', listener);
  return () => _removeEventListener('beforeunload', listener);
}
