Pod::Spec.new do |s|
  s.name             = 'magic_location'
  s.version          = '1.0.0'
  s.summary          = 'One approximate position for Flutter: the iOS half of magic_location.'
  s.description      = <<-DESC
Asks for the location while the app is in use and reads one approximate position with CLLocationManager.
                       DESC
  s.homepage         = 'https://anilcancakir.com/magic/location'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Anılcan Çakır' => 'anilcan.cakir@gmail.com' }

  s.source           = { :path => '.' }
  s.source_files     = 'magic_location/Sources/magic_location/**/*'
  s.dependency 'Flutter'

  s.platform = :ios, '15.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
