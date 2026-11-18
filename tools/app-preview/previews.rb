# App preview uploader for SafeZone AR (App Store Connect API via Spaceship).
#   previews.rb list
#   previews.rb upload <PREVIEW_TYPE> <locale>=<file.mp4> [...]      (replaces previews in that set)
require 'spaceship'

KEY = File.expand_path('~/.config/freq/yigit/fastlane_api_key.json')
APP_ID = '6833083545'

Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.from(filepath: KEY)
app = Spaceship::ConnectAPI::App.get(app_id: APP_ID)
version = app.get_edit_app_store_version(platform: Spaceship::ConnectAPI::Platform::IOS) ||
          app.get_app_store_versions.first
puts "app #{app.name} | version #{version.version_string} | state #{version.app_store_state || version.app_version_state}"
locs = version.get_app_store_version_localizations

case ARGV[0]
when 'list'
  locs.sort_by(&:locale).each do |loc|
    shots = loc.get_app_screenshot_sets.map { |s| "#{s.screenshot_display_type}:#{s.app_screenshots.to_a.size}" }
    prevs = loc.get_app_preview_sets.map { |s| "#{s.preview_type}:#{s.app_previews.to_a.size}" }
    puts format('%-8s shots %-60s previews %s', loc.locale, shots.join(' '), prevs.join(' '))
  end
when 'upload'
  type = ARGV[1]
  ARGV[2..].each do |pair|
    locale, path = pair.split('=', 2)
    loc = locs.find { |l| l.locale == locale } or abort("no localization #{locale}")
    set = loc.get_app_preview_sets.find { |s| s.preview_type == type } ||
          loc.create_app_preview_set(attributes: { previewType: type })
    set.app_previews.to_a.each { |p| puts "  #{locale}: deleting old preview #{p.id}"; p.delete! }
    t = Time.now
    preview = Spaceship::ConnectAPI::AppPreview.create(app_preview_set_id: set.id, path: path,
                                                       wait_for_processing: true, frame_time_code: '00:00:10:00')
    puts "  #{locale}: #{File.basename(path)} -> #{preview.id} #{preview.asset_delivery_state&.dig('state')} (#{(Time.now - t).round}s)"
  end
end
