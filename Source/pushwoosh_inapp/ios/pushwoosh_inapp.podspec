#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html
#
Pod::Spec.new do |s|
  s.name             = 'pushwoosh_inapp'
  s.version          = '2.3.28'
  s.summary          = 'Pushwoosh In-App Flutter plugin'
  s.homepage         = 'https://pushwoosh.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Pushwoosh' => 'support@pushwoosh.com' }
  s.source           = { :path => '.' }
  s.source_files = 'pushwoosh_inapp/Sources/pushwoosh_inapp/**/*'
  s.public_header_files = 'pushwoosh_inapp/Sources/pushwoosh_inapp/include/**/*.h'
  s.dependency 'Flutter'
  # pushwoosh_flutter.podspec already brings this subspec on CocoaPods; it is here so an app that lists the package still installs.
  s.dependency 'PushwooshXCFramework/PushwooshInApp'
  s.static_framework = true

  s.ios.deployment_target = '15.0'
end
