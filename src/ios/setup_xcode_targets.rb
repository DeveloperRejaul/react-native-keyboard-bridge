#!/usr/bin/env ruby
# Creates (or refreshes) the CustomKeyboardExtension (app extension) target in a React Native
# app's Xcode project, wired to this package's Swift sources, plus KeyboardSettingsModule (see
# docs/adr/ADR-008/api.md) onto the app target itself. This is the one manual step iOS can't
# avoid — Apple requires a distinct App Extension target for a custom keyboard, which no
# CocoaPod/npm install can fabricate on its own (see docs/adr/ADR-006). The extension runs real
# React Native (Hermes/JSI/Fabric, ADR-008) — its own Podfile target needs `use_react_native!`
# too; this script checks for that and prints the exact snippet if it's missing rather than
# editing the Podfile itself (see `bin/cli.js`).
#
# Idempotent by recreation, not by skipping: every run removes whichever of these targets/groups/
# file references already exist, then rebuilds them from the current file lists below. This is
# more reliable than trying to patch an existing target's file list in place as those lists
# change over time — Xcode project metadata is cheap to regenerate, unlike the source it points
# to.
#
# Usage: npx react-native-keyboard-bridge setup-ios [iosDir]
#   (or directly: ruby setup_xcode_targets.rb [iosDir] — iosDir defaults to ./ios)
#
# Requires the `xcodeproj` gem. If it's not on your default Ruby load path, install it with
# `gem install xcodeproj` or point GEM_PATH at a Ruby environment that has it (e.g. the one
# bundled with a local CocoaPods install).

require 'json'
require 'xcodeproj'
require 'pathname'

ios_dir = Pathname.new(File.expand_path(ARGV[0] || 'ios'))
raise "No such directory: #{ios_dir}" unless ios_dir.directory?

project_paths = Dir.glob(ios_dir.join('*.xcodeproj').to_s)
raise "No .xcodeproj found in #{ios_dir}" if project_paths.empty?
raise "Multiple .xcodeproj found in #{ios_dir} — pass a more specific iosDir: #{project_paths.join(', ')}" if project_paths.size > 1

project_path = project_paths.first
proj = Xcodeproj::Project.open(project_path)

app_target = proj.targets.find { |t| t.product_type == 'com.apple.product-type.application' }
raise "No application target found in #{project_path}" unless app_target

app_bundle_id =
  app_target.build_configurations.first&.build_settings&.[]('PRODUCT_BUNDLE_IDENTIFIER') ||
  raise("Could not read #{app_target.name}'s PRODUCT_BUNDLE_IDENTIFIER")

def common_settings(config, deployment_target: '15.1')
  config.build_settings['PRODUCT_NAME'] = '$(TARGET_NAME)'
  config.build_settings['SWIFT_VERSION'] = '5.0'
  config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = deployment_target
  config.build_settings['CODE_SIGN_STYLE'] = 'Automatic'
  config.build_settings['TARGETED_DEVICE_FAMILY'] = '1,2'
end

# -- Tear down whatever a previous run of this script created -----------------------------------

ext_name = 'CustomKeyboardExtension'
%W[#{ext_name} #{ext_name}Tests].each do |name|
  target = proj.targets.find { |t| t.name == name }
  next unless target

  embed_phase = app_target.copy_files_build_phases.find { |p| p.symbol_dst_subfolder_spec == :plug_ins }
  embed_phase&.files&.select { |f| f.file_ref == target.product_reference }&.each(&:remove_from_project)
  app_target.dependencies.select { |d| d.target == target }.each(&:remove_from_project)
  target.remove_from_project
  puts "Removed existing target #{name}"
end

%W[#{ext_name} #{ext_name}Tests].each do |name|
  group = proj.main_group.find_subpath(name, false)
  group&.remove_from_project
end
proj.main_group.files.select { |f| f.path == "#{ext_name}/Info.plist" }.each(&:remove_from_project)

# The app target's own KeyboardSettingsModule file references live in the same shared-source
# group removed above, so its build-phase entries need clearing too, before re-adding them from a
# freshly created group below.
shared_sources = %w[SharedServicesModule.swift SharedStore.swift KeySound.swift]
app_sources = %w[KeyboardSettingsModule.swift KeyboardSettingsModule.m] + shared_sources
app_target.source_build_phase.files
  .select { |f| app_sources.include?(File.basename(f.file_ref&.path.to_s)) }
  .each(&:remove_from_project)

# -- App-owned extension folder (branding + generated compiled JS, not shared library code) -----
# Scaffolded on first run if missing, so `setup-ios` alone is enough to get a working extension;
# edit CFBundleDisplayName afterwards to brand your own keyboard.

app_ext_dir = ios_dir.join(ext_name)
app_ext_dir.mkpath
info_plist_path = app_ext_dir.join('Info.plist')
unless info_plist_path.exist?
  File.write(info_plist_path, <<~PLIST)
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    \t<key>CFBundleDevelopmentRegion</key>
    \t<string>en</string>
    \t<key>CFBundleDisplayName</key>
    \t<string>My Custom Keyboard</string>
    \t<key>CFBundleExecutable</key>
    \t<string>$(EXECUTABLE_NAME)</string>
    \t<key>CFBundleIdentifier</key>
    \t<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    \t<key>CFBundleInfoDictionaryVersion</key>
    \t<string>6.0</string>
    \t<key>CFBundleName</key>
    \t<string>$(PRODUCT_NAME)</string>
    \t<key>CFBundlePackageType</key>
    \t<string>XPC!</string>
    \t<key>CFBundleShortVersionString</key>
    \t<string>$(MARKETING_VERSION)</string>
    \t<key>CFBundleVersion</key>
    \t<string>$(CURRENT_PROJECT_VERSION)</string>
    \t<key>NSExtension</key>
    \t<dict>
    \t\t<key>NSExtensionAttributes</key>
    \t\t<dict>
    \t\t\t<key>IsASCIICapable</key>
    \t\t\t<false/>
    \t\t\t<key>PrefersRightToLeft</key>
    \t\t\t<false/>
    \t\t\t<key>PrimaryLanguage</key>
    \t\t\t<string>en-US</string>
    \t\t\t<key>RequestsOpenAccess</key>
    \t\t\t<false/>
    \t\t</dict>
    \t\t<key>NSExtensionPointIdentifier</key>
    \t\t<string>com.apple.keyboard-service</string>
    \t\t<key>NSExtensionPrincipalClass</key>
    \t\t<string>$(PRODUCT_MODULE_NAME).KeyboardViewController</string>
    \t</dict>
    </dict>
    </plist>
  PLIST
  puts "Scaffolded #{info_plist_path} — edit CFBundleDisplayName to brand your own keyboard."
end

# app.json is the single source of the names index.js and the native side share. Plists are only
# rewritten when a value actually changes.
def update_plist(path, values)
  plist = File.exist?(path) ? Xcodeproj::Plist.read_from_path(path.to_s) : {}
  return if values.all? { |key, value| plist[key] == value }

  Xcodeproj::Plist.write_to_path(plist.merge(values), path.to_s)
  puts "Updated #{values.keys.join(', ')} in #{path}"
end

app_json_path = ios_dir.join('..', 'app.json')
app_json = app_json_path.exist? ? JSON.parse(app_json_path.read) : {}
keyboard_name = app_json.dig('keyboard', 'name') || app_json['name']
app_group_id = app_json.dig('keyboard', 'ios', 'appGroup')
update_plist(info_plist_path, 'KeyboardComponentName' => keyboard_name) if keyboard_name

# Lets the app and the extension, two processes, share storage (SharedStore.swift).
def enable_app_group(target, group_id, ios_dir, default_folder)
  target.build_configurations.each do |config|
    info_plist = config.build_settings['INFOPLIST_FILE']
    update_plist(ios_dir.join(info_plist.sub('$(SRCROOT)/', '')), 'KeyboardAppGroup' => group_id) if info_plist
    config.build_settings['CODE_SIGN_ENTITLEMENTS'] ||= "#{default_folder}/#{target.name}.entitlements"
    entitlements = ios_dir.join(config.build_settings['CODE_SIGN_ENTITLEMENTS'].sub('$(SRCROOT)/', ''))
    key = 'com.apple.security.application-groups'
    current = entitlements.exist? ? Xcodeproj::Plist.read_from_path(entitlements.to_s)[key] || [] : []
    update_plist(entitlements, key => current | [group_id])
  end
end
bundle_path = app_ext_dir.join('main.jsbundle')
unless bundle_path.exist?
  File.write(bundle_path, "// Placeholder — run `npx react-native-keyboard-bridge build-keyboard #{bundle_path}` to replace this.\n")
  puts "Scaffolded a placeholder #{bundle_path} — replace it by running build-keyboard."
end

# -- Rebuild --------------------------------------------------------------------------------

# This package's own Swift/JS sources (installed under node_modules) are referenced, not copied,
# so there is a single source of truth. lib_dir is computed relative to the .xcodeproj's own
# directory so this works regardless of where the consumer's project lives relative to
# node_modules.
lib_dir = Pathname.new(__dir__)
project_dir = Pathname.new(File.dirname(project_path))
relative_lib_dir = lib_dir.relative_path_from(project_dir).to_s
lib_group = proj.main_group.new_group(ext_name, relative_lib_dir)

ext_target = proj.new_target(:app_extension, ext_name, :ios, '15.1')

source_files = %w[
  KeyboardViewController.swift
  RNKeyboardBootstrap.swift
  KeyboardBridgeModule.swift
  KeyboardBridgeModule.m
].map { |rel| lib_group.new_reference(rel) }
shared_refs = shared_sources.map { |rel| lib_group.new_reference(rel) }
(source_files + shared_refs).each { |ref| ext_target.source_build_phase.add_file_reference(ref) }
lib_group.new_reference('SharedServicesMethods.h')

app_group = proj.main_group.new_group("#{ext_name}App", ext_name)
info_plist_ref = app_group.new_reference('Info.plist')
bundle_ref = app_group.new_reference('main.jsbundle')
ext_target.resources_build_phase.add_file_reference(bundle_ref)

ext_target.build_configurations.each do |config|
  common_settings(config)
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = "#{app_bundle_id}.#{ext_name}"
  config.build_settings['INFOPLIST_FILE'] = "#{ext_name}/Info.plist"
  config.build_settings['SKIP_INSTALL'] = 'NO'
  config.build_settings['GENERATE_INFOPLIST_FILE'] = 'NO'
  config.build_settings['MARKETING_VERSION'] = '1.0'
  config.build_settings['CURRENT_PROJECT_VERSION'] = '1'
end
_ = info_plist_ref # referenced via the group; kept for clarity that it's part of the app group

# Embed the extension into the host app (PlugIns) and add a target dependency so building the
# app also builds the extension.
app_target.add_dependency(ext_target)
embed_phase = app_target.copy_files_build_phases.find { |p| p.symbol_dst_subfolder_spec == :plug_ins }
embed_phase ||= app_target.new_copy_files_build_phase('Embed App Extensions')
embed_phase.symbol_dst_subfolder_spec = :plug_ins
embed_build_file = embed_phase.add_file_reference(ext_target.product_reference)
embed_build_file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

puts "Created target #{ext_name} (bundle id #{app_bundle_id}.#{ext_name})"

# KeyboardSettingsModule runs in the host app's own process (not the extension's) — see its own
# doc comment — so it's added to app_target, not ext_target, from the same shared source group.
%w[KeyboardSettingsModule.swift KeyboardSettingsModule.m].each do |rel|
  ref = lib_group.new_reference(rel)
  app_target.source_build_phase.add_file_reference(ref)
end
shared_refs.each { |ref| app_target.source_build_phase.add_file_reference(ref) }
puts "Added KeyboardSettingsModule to #{app_target.name} app target"

if app_group_id
  enable_app_group(app_target, app_group_id, ios_dir, app_target.name)
  enable_app_group(ext_target, app_group_id, ios_dir, ext_name)
  puts "Enabled App Group #{app_group_id}. Set RequestsOpenAccess to true in #{info_plist_path} for the" \
       ' keyboard to write shared data and use the clipboard, key sounds and haptics.'
end

proj.save
puts 'Saved project'
