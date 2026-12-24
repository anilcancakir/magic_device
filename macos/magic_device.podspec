Pod::Spec.new do |s|
  s.name             = 'magic_device'
  s.version          = '1.3.0'
  s.summary          = 'Device signals for Flutter: the macOS window fullscreen and device name channels.'
  s.description      = <<-DESC
Answers the magic_device/window channel for the window that holds the Flutter view,
magic_device/info with the computer's name, and magic_device/notification_permission.
                       DESC
  s.homepage         = 'https://anilcancakir.com/magic/device'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Anılcan Çakır' => 'anilcan.cakir@gmail.com' }

  s.source           = { :path => '.' }
  s.source_files     = 'magic_device/Sources/magic_device/**/*'

  s.dependency 'FlutterMacOS'

  s.platform = :osx, '10.15'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
