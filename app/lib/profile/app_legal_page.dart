import 'package:material_ui/material_ui.dart';

enum LegalDocument { privacy, terms, thirdParty }

class AppLegalPage extends StatelessWidget {
  const AppLegalPage({required this.document, super.key});

  final LegalDocument document;

  @override
  Widget build(BuildContext context) {
    final title = switch (document) {
      LegalDocument.privacy => '隐私政策',
      LegalDocument.terms => '用户服务协议',
      LegalDocument.thirdParty => '第三方服务说明',
    };
    final sections = switch (document) {
      LegalDocument.privacy => _privacySections,
      LegalDocument.terms => _termsSections,
      LegalDocument.thirdParty => _thirdPartySections,
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text('测试版协议草案：此页面用于提前建立应用内协议入口。正式公开运营前，必须根据实际上线的数据处理、服务器部署、SDK 清单和适用法律完成核验、补充生效日期并进行必要的法律审阅。'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('绒音 Rongyin · Beat 测试版',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('版本状态：测试版草案 · 生效日期：正式发布前另行确定',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
          const Divider(height: 28),
          for (final section in sections) ...[
            Text(section.$1,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            SelectableText(section.$2,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.7)),
            const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }
}

const _privacySections = <(String, String)>[
  ('一、适用范围',
    '本说明适用于绒音应用及其相关功能的测试版本。绒音目前仍在持续开发，功能、服务提供方和数据处理方式可能变化；每次重要变化应更新本政策，并在适当情况下重新征求用户同意。'),
  ('二、当前可能处理的信息',
    '''（1）本地音乐：用户主动选择导入的音频及其名称、时长等元数据，可能保存在当前设备或浏览器的应用存储中。
（2）本地偏好：主题、视觉效果、歌单、收藏、播放历史等设置或记录可能保存在设备本地。
（3）设备传感器：仅在用户主动开启重力感应时读取实现背景视差所需的运动数据；当前设计用途为本地视觉效果，不应将该数据用于识别用户或用于广告。
（4）账号与社区：账号、资料、动态、消息等联网功能正式开放前，应明确列出实际收集字段、用途、保存期限和服务器位置。本测试版并不代表所有这些联网能力均已投入生产。'''),
  ('三、第三方音乐平台',
    '用户可能主动添加第三方音乐平台的公开歌单链接。当前外部歌单入口仅在本机保存链接，不代表已完成第三方账号登录、歌单同步或音频播放。请勿向绒音输入第三方平台密码、Cookie、验证码或访问令牌。未来如接入官方授权登录或 SDK，将在正式启用前说明具体提供方、数据字段、处理目的、共享方式和退出授权方法，并按要求取得同意。'),
  ('四、权限使用',
    '应用可能根据用户主动使用的功能申请文件选择、音频播放、通知或传感器等系统权限。权限应在功能触发时按需申请；拒绝非必要权限不应影响无关功能。实际权限清单以各平台发布包的权限声明为准。'),
  ('五、信息共享与委托处理',
    '绒音不应出售用户个人信息。只有在提供用户主动请求的功能、履行法定义务或获得有效授权等必要情形下，才可按适用法律处理或向服务提供方提供必要信息。正式联网服务上线前，应逐项披露云服务、推送、崩溃分析、统计及其他 SDK 的实际名称和处理规则；当前不能将尚未核验的 SDK 或供应商描述为已经接入。'),
  ('六、保存、删除与安全',
    '本地数据可随用户清除应用数据或卸载应用而丢失；不同平台的备份行为可能不同。未来服务器端账号数据应提供查询、更正、删除和注销渠道，并公布保存期限、备份清理周期和安全措施。用户可以通过应用内账号入口提出相关请求；当前测试版尚未提供完整的生产级数据管理后台。'),
  ('七、未成年人保护',
    '绒音应根据适用法律和实际服务地区落实未成年人个人信息保护要求。若某项服务依法需要监护人同意，应在收集相关信息前提供适当流程；不得以测试功能为由规避该要求。'),
  ('八、政策更新与联系',
    '当数据处理目的、方式、范围或第三方服务发生重要变化时，应更新本政策并通过应用公告等适当方式通知。正式版本应在此处补充运营主体名称、联系邮箱或其他有效联系渠道，以及投诉和个人信息权利请求方式。'),
];

const _termsSections = <(String, String)>[
  ('一、协议范围',
    '本协议适用于用户使用绒音 Rongyin 应用及相关服务。当前版本属于 Beat 测试版，部分功能可能不稳定、暂不可用或使用本地演示数据。正式运营前应补充运营主体、服务联系方式、争议解决方式和正式生效日期。'),
  ('二、账号与安全',
    '用户应妥善管理自己的绒音账号和验证信息，不得冒用他人身份或未经授权使用他人账号。绒音账号与网易云音乐、QQ 音乐等第三方平台账号相互独立；不得将第三方平台密码交给绒音。'),
  ('三、音乐内容与知识产权',
    '用户只能上传、发布或分享自己创作、拥有合法权利或已取得必要授权的内容。用户应尊重音乐作品、录音制品、表演、图片、商标及其他权利。收到可信的侵权通知后，平台可依法采取限制展示、下架或其他必要措施，并提供申诉渠道。'),
  ('四、第三方平台',
    '第三方音乐平台由其各自运营者提供，受其服务协议、隐私政策和授权规则约束。绒音不承诺能够访问或播放第三方平台的全部歌曲、会员内容或歌单。不得通过绒音绕过付费、DRM、地区限制、访问控制或平台授权限制，也不得未经许可向其他用户转发受限音频。'),
  ('五、合理使用与禁止行为',
    '用户不得利用服务从事违法活动、侵害他人权益、传播恶意程序、干扰服务运行、滥用接口、规避访问控制或实施未经授权的数据抓取。用户发布的内容及其行为由用户依法承担相应责任。'),
  ('六、测试版服务',
    '测试版可能出现数据丢失、功能调整、服务中断或兼容性问题。用户应自行保留重要内容的备份。绒音会在合理范围内修复问题，但测试版不承诺所有功能持续可用。'),
  ('七、协议变更与终止',
    '重大协议变更应以适当方式通知用户。用户可以停止使用服务；正式联网账号功能上线后，应提供可用的账号注销和数据删除流程，并说明依法需要保留的信息及期限。'),
];

const _thirdPartySections = <(String, String)>[
  ('一、当前状态',
    '当前外部音乐平台入口仅保存用户主动粘贴的歌单链接。该入口尚未实现第三方账号 OAuth 授权、Cookie 读取、歌单内容抓取或平台音频播放。当前页面不应被理解为已经与网易云音乐、QQ 音乐、酷狗或酷我建立官方合作。'),
  ('二、未来接入原则',
    '未来优先采用平台公开且允许使用的 API、官方 SDK 或明确授权的嵌入式播放器。接入前应核对平台开发者条款、授权范围、地区限制、会员权限和展示规范。若某平台不允许在绒音内播放，则只提供合规的外部跳转或不提供该能力。'),
  ('三、SDK 与服务清单',
    '正式发布版本应在此处逐项列出实际集成的第三方 SDK 或服务，包括名称、运营主体、用途、收集的信息类型、处理方式、隐私政策链接和触发时机。开发依赖不等于已启用 SDK；在完成最终构建清单核验前，不在此虚构供应商或数据收集项目。'),
  ('四、用户选择',
    '用户应能在功能设置中管理可选的第三方账号连接，并可按平台规则解除授权。第三方平台的账号、歌单和播放权限仍由该平台管理。'),
];
