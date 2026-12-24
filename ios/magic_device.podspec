Pod::Spec.new do |s|
  s.name             = 'magic_device'
  s.version          = '1.3.0'
  s.summary          = 'Device signals for Flutter: the iOS secure screen and device name channels.'
  s.description      = <<-DESC
Answers the magic_device/secure_screen channel for the window that holds the Flutter view,
magic_device/info with the device's name, and magic_device/notification_permission.
                       DESC
  s.homepage         = 'https://anilcancakir.com/magic/device'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Anılcan Çakır' => 'anilcan.cakir@gmail.com' }

  s.source           = { :path => '.' }
  s.source_files     = 'magic_device/Sources/magic_device/**/*'

  s.dependency 'Flutter'

  s.platform = :ios, '15.0'
  # Flutter.framework does not contain an i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
