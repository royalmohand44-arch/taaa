import Flutter
import CoreLocation
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, CLLocationManagerDelegate {
  private let qiblaLocationManager = CLLocationManager()
  private var pendingDeclinationResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    }
    GeneratedPluginRegistrant.register(with: self)
    let didFinishLaunching = super.application(application, didFinishLaunchingWithOptions: launchOptions)

    if let controller = window?.rootViewController as? FlutterViewController {
      let qiblaChannel = FlutterMethodChannel(
        name: "app.mr1.taaa/qibla",
        binaryMessenger: controller.binaryMessenger
      )
      qiblaChannel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "getMagneticDeclination" else {
          result(FlutterMethodNotImplemented)
          return
        }
        self?.requestMagneticDeclination(result)
      }
    }

    return didFinishLaunching
  }

  private func requestMagneticDeclination(_ result: @escaping FlutterResult) {
    guard CLLocationManager.headingAvailable() else {
      result(FlutterError(
        code: "heading_unavailable",
        message: "This device does not provide compass heading.",
        details: nil
      ))
      return
    }
    guard pendingDeclinationResult == nil else {
      result(FlutterError(
        code: "heading_request_in_progress",
        message: "A compass calibration request is already in progress.",
        details: nil
      ))
      return
    }

    pendingDeclinationResult = result
    qiblaLocationManager.delegate = self
    qiblaLocationManager.headingFilter = kCLHeadingFilterNone

    switch qiblaLocationManager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      startHeadingUpdates()
    case .notDetermined:
      qiblaLocationManager.requestWhenInUseAuthorization()
    default:
      finishDeclination(FlutterError(
        code: "location_permission_denied",
        message: "Location permission is required to determine true north.",
        details: nil
      ))
    }

    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in
      guard self?.pendingDeclinationResult != nil else { return }
      self?.finishDeclination(FlutterError(
        code: "heading_timeout",
        message: "Timed out while calibrating the compass.",
        details: nil
      ))
    }
  }

  private func startHeadingUpdates() {
    qiblaLocationManager.startUpdatingLocation()
    qiblaLocationManager.startUpdatingHeading()
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard pendingDeclinationResult != nil else { return }
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse:
      startHeadingUpdates()
    case .denied, .restricted:
      finishDeclination(FlutterError(
        code: "location_permission_denied",
        message: "Location permission is required to determine true north.",
        details: nil
      ))
    default:
      break
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
    guard newHeading.trueHeading >= 0 else { return }
    finishDeclination(newHeading.trueHeading - newHeading.magneticHeading)
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    if let locationError = error as? CLError, locationError.code == .locationUnknown {
      return
    }
    finishDeclination(FlutterError(
      code: "heading_failed",
      message: error.localizedDescription,
      details: nil
    ))
  }

  private func finishDeclination(_ value: Any) {
    guard let result = pendingDeclinationResult else { return }
    pendingDeclinationResult = nil
    qiblaLocationManager.stopUpdatingHeading()
    qiblaLocationManager.stopUpdatingLocation()
    result(value)
  }
}
