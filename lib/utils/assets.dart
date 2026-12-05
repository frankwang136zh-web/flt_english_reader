import 'package:flutter/material.dart';

String iconPath(String name, {bool isLight = false}) =>
    'assets/icons/$name${isLight ? '_light' : ''}.png';

class AppAssets {
  final Brightness theme;
  AppAssets(this.theme);

  String get iconTabHome => iconPath('icon_tab_home', isLight: theme == .light);
  String get iconSideTabHome =>
      iconPath('icon_tab_home_side', isLight: theme == .light);
  String get iconTabFavorite => iconPath('icon_tab_favorite');
  String get iconTabProfile => iconPath('icon_tab_profile');
  String get iconTabSearch => iconPath('icon_tab_search');

  String get iconLogo => iconPath('seava_logo_s', isLight: theme == .light);

  String get iconCellularData => iconPath('icon_cellular_data');
  String get iconClock => iconPath('icon_clock');
  String get iconGear => iconPath('icon_gear');
  String get iconGlobal => iconPath('icon_global');
  String get iconInfoCircle => iconPath('icon_info_circle');
  String get iconMessage => iconPath('icon_message');
  String get iconMoonInSun => iconPath('icon_sun_moon');
  String get iconTt => iconPath('icon_tt');
  String get iconChevronRight2 => iconPath('icon_chevron_right_2');
  String get iconShare => iconPath('icon_share');
  String get iconLandscapeFullscreen => iconPath("icon_landscape_full_screen");

  String get iconSideMenu => iconPath('icon_side_menu');

  String get iconClose => iconPath('icon_xmark');
  String get iconBack => iconPath('icon_chevron_left');
  String get iconChevronRight => iconPath('icon_chevron_right_small');

  String get iconApple => iconPath('icon_apple');
  String get iconGoogleG => iconPath('icon_google_g');
  String get iconFacebook => iconPath('icon_facebook');

  String get iconCheckmark => iconPath('icon_checkmark');

  String get iconFavoriteEmpty => iconPath('icon_favorite_empty');
  String get iconLoginGuard => iconPath('icon_login_guard');

  String get iconArrowForwark => iconPath('icon_arrow_forward');
  String get iconMore => iconPath('icon_more');
  String get iconPlaySettings => iconPath('icon_play_setting');
  String get iconTapVibration => iconPath('icon_tap_vib');

  String get testAd => iconPath('adtest1');
  String get testAd2 => iconPath('testad2');

  String get iconPlaybackSpeed => iconPath("icon_playback_speed");
  String get iconPlaybackForward10s => iconPath("icon_playback_forward_10");
  String get iconPlaybackBackward10s => iconPath("icon_playback_backward_10");
  String get iconEpisodeSelection => iconPath("icon_episode_selection");
  String get iconSubtitle => iconPath("icon_subtitle");
  String get iconCleanScreenEnter => iconPath("icon_full_screen_enter");
  String get iconCleanScreenExit => iconPath("icon_full_screen_exit");

  String get iconEnterFullScreen => iconPath("icon_orientation_change");

  String get iconPlay => iconPath("icon_play");
  String get iconPuase => iconPath("icon_puase");

  String get imgTransHeaderView => iconPath("img_trans_header");
  String get iconFile => iconPath("icon_file");

  factory AppAssets.assetsWithTheme(Brightness theme) {
    return AppAssets(theme);
  }
}
