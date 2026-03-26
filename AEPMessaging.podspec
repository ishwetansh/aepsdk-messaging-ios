Pod::Spec.new do |s|
  s.name         = "AEPMessaging"
  s.version      = "5.11.0"
  s.summary      = "Messaging extension for Adobe Experience Cloud SDK. Written and maintained by Adobe."
  s.description  = <<-DESC
                   The Messaging extension is used in conjunction with Adobe Journey Optimizer and Adobe Experience Platform to deliver in-app and push messages.
                   DESC

  s.homepage     = "https://github.com/adobe/aepsdk-messaging-ios.git"
  s.license      = { :type => "Apache License, Version 2.0", :file => "LICENSE" }
  s.author       = "Adobe Experience Platform Messaging SDK Team"
  s.source       = { :git => 'https://github.com/adobe/aepsdk-messaging-ios.git', :tag => s.version.to_s }

  s.platform      = :ios, "12.0"
  s.swift_version = '5.1'

  s.pod_target_xcconfig = { 'BUILD_LIBRARY_FOR_DISTRIBUTION' => 'YES' }

  s.default_subspec = 'Main'

  # Main SDK — requires AEPCore and related dependencies.
  # Use in your main app target: pod 'AEPMessaging'
  s.subspec 'Main' do |main|
    main.dependency 'AEPCore',                  '>= 5.8.0', '< 6.0.0'
    main.dependency 'AEPServices',              '>= 5.8.0', '< 6.0.0'
    main.dependency 'AEPEdge',                  '>= 5.0.2', '< 6.0.0'
    main.dependency 'AEPEdgeIdentity',          '>= 5.0.0', '< 6.0.0'
    main.dependency 'AEPMessagingLiveActivity', '>= 5.7.0', '< 6.0.0'
    main.source_files = 'AEPMessaging/Sources/**/*.swift'
  end

  # Lightweight rich-push helper for Notification Service Extensions.
  # No AEPCore/AEPServices dependencies — safe for use in app extensions.
  # Use in your NSE target: pod 'AEPMessaging/Notification'
  s.subspec 'Notification' do |notif|
    notif.source_files = 'AEPMessagingNotification/Sources/**/*.swift'
  end

end
