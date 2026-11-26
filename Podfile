# Uncomment the next line to define a global platform for your project
platform :ios, '17.0'

target 'PadeLovers' do
  # Comment the next line if you don't want to use dynamic frameworks
  use_frameworks!

  # Pods for PadeLovers
  pod 'SwiftLint'
  pod 'RxSwift', '~> 6.5.0'
  pod 'RxCocoa', '~> 6.5.0'
  
  target 'PadeLoversTests' do
    inherit! :search_paths
    # Pods for testing
  end
end

post_install do |installer|
    # Get main project development team id
    dev_team = ""
    project = installer.aggregate_targets[0].user_project
    project.targets.each do |target|
        target.build_configurations.each do |config|
            if dev_team.empty? and !config.build_settings['DEVELOPMENT_TEAM'].nil?
                dev_team = config.build_settings['DEVELOPMENT_TEAM']
            end
        end
    end

    # Pod の最低対応 iOS をアプリ（17.0）に揃える。
    # RxSwift などの podspec は iOS 9.0 を指定しており、Xcode 27.2 では対応範囲（15.0〜）外としてビルドが止まるため
    installer.pods_project.targets.each do |target|
        target.build_configurations.each do |config|
            config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
        end
    end

    # Fix bundle targets' 'Signing Certificate' to 'Sign to Run Locally'
    installer.pods_project.targets.each do |target|
        if target.respond_to?(:product_type) and target.product_type == "com.apple.product-type.bundle"
            target.build_configurations.each do |config|
                config.build_settings['DEVELOPMENT_TEAM'] = dev_team
            end
        end
    end
end
