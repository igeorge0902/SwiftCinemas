// AppDelegate.swift
// Created by Gyorgy Gaspar on 2026.05.23.

import Contacts
import CoreData
import CoreLocation
import FirebaseCore
import FirebaseMessaging
import Realm
import SwiftyJSON
import UIKit
import UserNotifications

@MainActor var expiryDate: Date?
@main
class AppDelegate: UIResponder, UIApplicationDelegate, @MainActor CLLocationManagerDelegate {
    // MARK: Internal

    var window: UIWindow?
    var locationManager: CLLocationManager?
    var contactStore: CNContactStore?
    var socketManager: WebSocketManager?
    let screenEventPresenter = AppWideScreenEventPresenter()

    /// Shared networking stack: ``RealmResponseCache`` + ``SessionHeaderProvider`` + typed services (``MbooksService``,
    /// ``LoginGatewayService``, ``ImageResourceService``, ``RapidMovieDatabaseService``).
    lazy var services: AppServices = {
        let cache = RealmResponseCache()
        let client = APIClient(
            baseURL: URL(string: URLManager.baseURL)!,
            session: .sharedCustomSession,
            cache: cache,
            headers: SessionHeaderProvider()
        )
        return AppServices(
            apiClient: client,
            mbooks: MbooksService(apiClient: client),
            loginGateway: LoginGatewayService(apiClient: client),
            images: ImageResourceService(apiClient: client),
            rapidMovieDatabase: RapidMovieDatabaseService(apiClient: client)
        )
    }()

    // MARK: - Core Data stack

    lazy var applicationDocumentsDirectory: URL = {
        // The directory the application uses to store the Core Data store file. This code uses a directory named
        // "org.CoreData" in the application's documents Application Support directory.
        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        return urls[urls.count - 1]
    }()

    func application(
        _: UIApplication, willFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        setenv("CFNETWORK_DIAGNOSTICS", "3", 1)
        return true
    }

    func application(
        _: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = .darkGray
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor.white]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]

        let buttonAppearance = UIBarButtonItemAppearance()
        buttonAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.white]
        buttonAppearance.highlighted.titleTextAttributes = [.foregroundColor: UIColor.white]
        buttonAppearance.disabled.titleTextAttributes = [.foregroundColor: UIColor.lightGray]
        buttonAppearance.focused.titleTextAttributes = [.foregroundColor: UIColor.white]

        navAppearance.buttonAppearance = buttonAppearance
        navAppearance.doneButtonAppearance = buttonAppearance
        navAppearance.backButtonAppearance = buttonAppearance

        navAppearance.shadowColor = .clear

        // Apply
        let navBar = UINavigationBar.appearance()
        navBar.standardAppearance = navAppearance
        navBar.scrollEdgeAppearance = navAppearance
        navBar.compactAppearance = navAppearance
        navBar.compactScrollEdgeAppearance = navAppearance
        navBar.tintColor = .gray

        let barButtonItem = UIBarButtonItem.appearance()
        barButtonItem.tintColor = .white
        barButtonItem.setBackgroundImage(UIImage(), for: .normal, barMetrics: .default)
        barButtonItem.setBackgroundImage(UIImage(), for: .highlighted, barMetrics: .default)
        barButtonItem.setBackgroundImage(UIImage(), for: .disabled, barMetrics: .default)
        barButtonItem.setBackButtonBackgroundImage(UIImage(), for: .normal, barMetrics: .default)

        contactStore = CNContactStore()
        contactStore!.requestAccess(for: .contacts) { succeeded, err in
            guard err == nil, succeeded else {
                return
            }
        }

        checkRealm()
        bootstrapDataManagers()
        requestNotificationPermission()
        requestLocationPermission()
        loadLocations()
        setupFirebase()

        registerForPushNotifications()

        let urls = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        print("dB location: \(urls[urls.count - 1] as URL)")

        socketManager = WebSocketManager.shared
        socketManager?.onScreenEvent = { [weak self] event in
            self?.screenEventPresenter.show(event)
        }
        socketManager?.connect()

        return true
    }

    func applicationWillResignActive(_: UIApplication) {
        screenEventPresenter.deactivate()
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of
        // temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the
        // application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and throttle down OpenGL ES frame rates. Games should
        // use this method to pause the game.
    }

    func applicationDidEnterBackground(_: UIApplication) {
        screenEventPresenter.deactivate()
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application
        // state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate:
        // when the user quits.
    }

    func applicationWillEnterForeground(_: UIApplication) {
        // Called as part of the transition from the background to the inactive state; here you can undo many of the
        // changes made on entering the background.
    }

    func applicationDidBecomeActive(_: UIApplication) {
        screenEventPresenter.activate(in: window)
        // Restart any tasks that were paused (or not yet started) while the application was inactive. If the
        // application was previously in the background, optionally refresh the user interface.
    }

    /// Request notification permission
    func requestNotificationPermission() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            if granted {
                print("Notification permission granted.")
            } else {
                print("Notification permission denied.")
            }
        }
    }

    func requestLocationPermission() {
        locationManager = CLLocationManager()
        locationManager?.delegate = self

        // First, request 'when in use' authorization
        locationManager?.requestWhenInUseAuthorization()

        // Then, upgrade to 'always' authorization (this must be done after 'when in use' is granted)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if CLLocationManager.authorizationStatus() == .authorizedWhenInUse {
                self.locationManager?.requestAlwaysAuthorization()
                self.locationManager!.allowsBackgroundLocationUpdates = true
            }
        }
    }

    /// Trigger a notification when entering the geofence
    func locationManager(_: CLLocationManager, didEnterRegion region: CLRegion) {
        sendNotification(title: "You’re near, body!", body: "You are near to \(region.identifier).")
    }

    func locationManager(_: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        switch status {
        case .notDetermined:
            print("Location permission not determined yet")
        case .restricted, .denied:
            print("Location permission denied")
        case .authorizedWhenInUse:
            print("Granted 'When In Use' permission, requesting 'Always'...")
            locationManager?.requestAlwaysAuthorization()
        case .authorizedAlways:
            print("Granted 'Always' permission")
        @unknown default:
            break
        }
    }

    func sendNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString, content: content, trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    func loadLocations() {
        let geofenceManager = GeofenceManager()

        Task { @MainActor in
            do {
                let data = try await self.services.mbooks.locations()
                let json = try JSON(data: data)
                if let list = json["locations"].object as? NSArray {
                    for i in 0 ..< list.count {
                        if let dataBlock = list[i] as? NSDictionary {
                            let name = dataBlock["name"] as? String
                            let latitude = dataBlock["latitude"] as! Double
                            let longitude = dataBlock["longitude"] as! Double

                            geofenceManager.addGeofence(
                                latitude: latitude, longitude: longitude, radius: 500, identifier: name!
                            )
                        }
                    }
                }
            } catch {
                NSLog("loadLocations: %@", error.localizedDescription)
            }
        }
    }

    func checkRealm() {
        let p = NSPredicate(format: "url == %@", argumentArray: [URLManager.mbooks("/movies/paging")])

        // Query
        if let results = CachedResponse.objects(with: p) as AnyObject?, results.count > 0 {
            for _ in 0 ..< results.count {
                let data = results.object(at: 0) as? CachedResponse
                if (data?.timestamp.addingTimeInterval(3600))! < Date() {
                    let realm = RLMRealm.default()
                    realm.beginWriteTransaction()
                    realm.delete(results.object(at: 0) as! RLMObject)

                    do {
                        try realm.commitWriteTransaction()

                    } catch {
                        print("Something went wrong!")
                    }
                }
            }
        }
    }

    func setupFirebase() {
        //  let environment = Bundle.main.object(forInfoDictionaryKey: "ENVIRONMENT") as? String ?? "prod"
        //  let plistFileName = environment == "dev" ? "GoogleService-Info-Dev" : "GoogleService-Info-Prod"

        let plistFileName = "FireBaseGoogleService-Info"
        if
            let filePath = Bundle.main.path(forResource: plistFileName, ofType: "plist"),
            let options = FirebaseOptions(contentsOfFile: filePath) {
            FirebaseApp.configure(options: options)
        } else {
            fatalError("Could not load Firebase configuration file.")
        }
    }

    func registerForPushNotifications() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }

    func application(
        _: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let token = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("Device Token: \(token)") // Send this token to your server
    }

    func application(_: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Failed to register: \(error.localizedDescription)")
    }

    func applicationWillTerminate(_: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also
        // applicationDidEnterBackground:.
    }

    func application(_: UIApplication, open _: URL, sourceApplication _: String?, annotation _: Any)
        -> Bool {
        false
    }

    func applicationDidReceiveMemoryWarning(_: UIApplication) {}

    // MARK: Private

    private func bootstrapDataManagers() {
        let container = services
        MoviesDataManager.shared.inject(appServices: container)
        SeatsDataManager.shared.inject(appServices: container)
        VenuesDataManager.shared.inject(appServices: container)
        DatesDataManager.shared.inject(appServices: container)
        LocationsDataManager.shared.inject(appServices: container)
        AuthDataManager.shared.inject(appServices: container)
        CheckoutDataManager.shared.inject(appServices: container)
        BasketDataManager.shared.inject(appServices: container)
        AdminDataManager.shared.inject(appServices: container)
        NewsEventsDataManager.shared.inject(appServices: container)
    }
}

extension AppDelegate: @MainActor UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent _: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        print("User interacted with notification: \(response.notification.request.content.userInfo)")
        completionHandler()
    }
}
