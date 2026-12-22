#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <flutter_windows.h>
#include <shellapi.h>

#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  drag_drop_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "com.kodebineri.arsiran.draw/drag_drop",
          &flutter::StandardMethodCodec::GetInstance());
  DragAcceptFiles(GetHandle(), TRUE);
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (GetHandle()) {
    DragAcceptFiles(GetHandle(), FALSE);
  }
  drag_drop_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_DROPFILES: {
      HDROP drop = reinterpret_cast<HDROP>(wparam);
      if (!drag_drop_channel_) {
        DragFinish(drop);
        return 0;
      }
      UINT file_count = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
      flutter::EncodableList paths;
      for (UINT i = 0; i < file_count; ++i) {
        UINT length = DragQueryFileW(drop, i, nullptr, 0);
        if (length == 0) {
          continue;
        }
        std::wstring buffer(length + 1, L'\0');
        UINT copied = DragQueryFileW(drop, i, buffer.data(), length + 1);
        buffer.resize(copied);
        std::string path = Utf8FromUtf16(buffer.c_str());
        if (!path.empty()) {
          paths.push_back(flutter::EncodableValue(path));
        }
      }
      POINT point;
      DragQueryPoint(drop, &point);
      DragFinish(drop);
      double scale = FlutterDesktopGetDpiForHWND(hwnd) / 96.0;
      if (scale <= 0.0) {
        scale = 1.0;
      }
      flutter::EncodableMap args = {
          {flutter::EncodableValue("type"), flutter::EncodableValue("drop")},
          {flutter::EncodableValue("x"),
           flutter::EncodableValue(static_cast<double>(point.x) / scale)},
          {flutter::EncodableValue("y"),
           flutter::EncodableValue(static_cast<double>(point.y) / scale)},
          {flutter::EncodableValue("paths"), flutter::EncodableValue(paths)},
      };
      drag_drop_channel_->InvokeMethod(
          "dragEvent",
          std::make_unique<flutter::EncodableValue>(args));
      return 0;
    }
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
