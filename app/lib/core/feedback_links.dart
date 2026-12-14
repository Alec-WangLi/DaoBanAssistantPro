// app/lib/core/feedback_links.dart
//
// App 内「问题反馈」要打开的外部地址。**唯一出处**：界面、测试都引用这里，
// 不在 `about_screen.dart` 里另抄字符串。
//
// 两个平台都没有公开的「按用户 ID 直达私信会话」scheme，所以这里只承诺
// 「一键打开主页 / 搜索页」，私信或评论由用户在目标 App 里再点一下：
//   · 酷安：`coolmarket://www.coolapk.com/u/<uid>`（酷安网页自己的「打开 App」
//     写法），未装酷安时回落 `https://www.coolapk.com/u/<uid>`（游客可看）。
//   · 小红书：用户给的是「小红书号」，不是主页 URL 里的 24 位 user_id，所以走
//     搜索入口 `xhsdiscover://search/result?keyword=<小红书号>`；用户点进搜索结果
//     里的主页后即可私信。拿到主页分享链接里的 user_id 后可改成直达主页。
class FeedbackLinks {
  FeedbackLinks._();

  /// 作者的酷安 uid（用户 2026-12-14 提供：https://www.coolapk.com/u/1181167）。
  static const String coolapkUid = '1181167';

  /// 作者的小红书号（用户 2026-12-14 提供）。
  static const String xiaohongshuRedId = '4893397098';

  /// 先 App scheme、再网页；`AlarmService.openUrl` 按顺序试，第一个成功即停。
  static const List<String> coolapk = <String>[
    'coolmarket://www.coolapk.com/u/$coolapkUid',
    'https://www.coolapk.com/u/$coolapkUid',
  ];

  static const List<String> xiaohongshu = <String>[
    'xhsdiscover://search/result?keyword=$xiaohongshuRedId',
    'https://www.xiaohongshu.com/search_result?keyword=$xiaohongshuRedId',
  ];
}
