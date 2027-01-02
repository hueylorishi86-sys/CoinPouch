import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var permissionsChannel: FlutterMethodChannel?
  private var speechInputChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    registerPermissionsChannel(messenger: messenger)
    registerSpeechInputChannel(messenger: messenger)
  }

  private func registerPermissionsChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.hueylorishi.coinpouch/permissions",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "checkPermissions":
        self.fetchLivePermissions { snapshot in
          DispatchQueue.main.async {
            result(snapshot)
          }
        }
      case "requestPermission":
        let args = call.arguments as? [String: Any]
        let permission = args?["permission"] as? String ?? ""
        self.handleRequestPermission(permission, result: result)
      case "openAppSettings":
        self.openSystemAppSettings(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    permissionsChannel = channel
  }

  private func registerSpeechInputChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.hueylorishi.coinpouch/speech_input",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "checkAvailability":
        let micGranted = AVAudioSession.sharedInstance().recordPermission == .granted
        DispatchQueue.main.async {
          result([
            "available": false,
            "hasPermission": micGranted,
            "hasRecognitionService": false,
            "hasRecognizerActivity": false,
            "isOfflineEngine": false,
          ])
        }
      case "openVoiceSettings":
        self.openSystemAppSettings(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    speechInputChannel = channel
  }

  private func fetchLivePermissions(completion: @escaping ([String: Bool]) -> Void) {
    let cameraGranted = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    let microphoneGranted = AVAudioSession.sharedInstance().recordPermission == .granted

    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let notificationsGranted: Bool
      switch settings.authorizationStatus {
      case .authorized, .provisional, .ephemeral:
        notificationsGranted = true
      default:
        notificationsGranted = false
      }
      completion([
        "microphone": microphoneGranted,
        "camera": cameraGranted,
        "notifications": notificationsGranted,
        "exactAlarm": true,
      ])
    }
  }

  private func handleRequestPermission(_ permission: String, result: @escaping FlutterResult) {
    let resolveFresh: () -> Void = { [weak self] in
      guard let self = self else { return }
      self.fetchLivePermissions { snapshot in
        DispatchQueue.main.async {
          result(snapshot)
        }
      }
    }

    switch permission {
    case "camera":
      if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
        AVCaptureDevice.requestAccess(for: .video) { _ in
          resolveFresh()
        }
      } else {
        resolveFresh()
      }
    case "microphone":
      if AVAudioSession.sharedInstance().recordPermission == .undetermined {
        AVAudioSession.sharedInstance().requestRecordPermission { _ in
          resolveFresh()
        }
      } else {
        resolveFresh()
      }
    case "notifications":
      UNUserNotificationCenter.current().requestAuthorization(
        options: [.alert, .badge, .sound]
      ) { _, _ in
        resolveFresh()
      }
    case "exactAlarm":
      resolveFresh()
    default:
      resolveFresh()
    }
  }

  private func openSystemAppSettings(result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard let url = URL(string: UIApplication.openSettingsURLString),
            UIApplication.shared.canOpenURL(url) else {
        result(false)
        return
      }
      UIApplication.shared.open(url, options: [:]) { success in
        result(success)
      }
    }
  }
}
