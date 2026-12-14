// app/lib/core/feedback_links.dart
//
// App 内「问题反馈」要打开的外部地址。**唯一出处**：界面、测试都引用这里，
// 不在 `about_screen.dart` 里另抄字符串。
//
// 两个平台都没有公开的「按用户 ID 直达私信会话」scheme，所以这里只承诺
// 「一键打开主页 / 搜索页」，私信或评论由用户在目标 App 里再点一下：
//   · 酷安：`coolmarket://www.coolapk.com/u/<uid>`（酷安网页自己的「打开 App」
//     写法），未装酷安时回落 `https://www.coolapk.com/u/<uid>`（游客可看）。
//   · 小红书：`xhsdiscover://user/<user_id>`（主）→
//     `xiaohongshu://user/profile?user_id=<user_id>`（备用写法）→ 网页主页。
//     2026-12-14 用户给了主页分享短链，解析出 24 位 user_id 后改为直达主页。
class FeedbackLinks {
  FeedbackLinks._();

  /// 作者的酷安 uid（用户 2026-12-14 提供：https://www.coolapk.com/u/1181167）。
  static const String coolapkUid = '1181167';

  /// 作者小红书主页的 24 位 user_id（2026-12-14 从分享短链
  /// `https://xhslink.com/o/3aLhc58PFZT` 解析：`/user/profile/656fdec2…135bb`）。
  /// 注意它**不是** 10 位「小红书号」，主页 URL 与 App scheme 都只认这个。
  static const String xiaohongshuUserId = '656fdec200000000190135bb';

  /// 先 App scheme、再网页；`AlarmService.openUrl` 按顺序试，第一个成功即停。
  static const List<String> coolapk = <String>[
    'coolmarket://www.coolapk.com/u/$coolapkUid',
    'https://www.coolapk.com/u/$coolapkUid',
  ];

  static const List<String> xiaohongshu = <String>[
    'xhsdiscover://user/$xiaohongshuUserId',
    'xiaohongshu://user/profile?user_id=$xiaohongshuUserId',
    'https://www.xiaohongshu.com/user/profile/$xiaohongshuUserId',
  ];
}
