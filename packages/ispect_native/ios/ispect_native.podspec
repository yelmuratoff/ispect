Pod::Spec.new do |s|
  s.name             = 'ispect_native'
  s.version          = '0.0.1'
  s.summary          = 'Logs why the last launch of a Flutter app ended, native requests and native logs.'
  s.homepage         = 'https://github.com/yelmuratoff/ispect'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = 'ISpect contributors'
  s.source           = { :path => '.' }
  s.source_files     = 'ispect_native/Sources/ispect_native/**/*.swift'
  s.resource_bundles = {
    'ispect_native_privacy' => ['ispect_native/Sources/ispect_native/PrivacyInfo.xcprivacy']
  }
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386'
  }
  s.swift_version = '5.0'
end
