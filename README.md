# ChaoxingSignFaker HarmonyOS 版

基于 HarmonyOS NEXT（ArkTS / ArkUI）实现的「学习通课程与签到助手」，面向本人学习通账号使用。

## 功能

- 学习通账号密码登录、退出登录、本地清除账号数据
- 添加和管理代签账号，支持扫码或分享链接导入
- 课程列表查看、收藏课程、仅显示收藏课程
- 签到活动列表查看（按课程汇总、按时间排序、手动刷新）
- 本人签到：
  - 签到码签到（密码签到）
  - 手势签到
  - 位置签到（支持手动输入经纬度与位置描述）
  - 二维码签到（支持扫码、相册识别与手动粘贴二维码内容，签到前校验二维码是否过期）
  - 拍照签到（支持从相册选图，JPEG 压缩后上传；老师未要求拍照时可直接签到）
- 签到提交遇到滑块验证码时弹出拼图滑块验证
- 查看课程群聊中的签到活动，并在课程页定时检查近期群聊签到
- 依据学习通课表提示当前课程的可用签到
- 在本机记录课程签到活动打开时段，并在相似时段提示近期活动
- 按签到方式记录成功次数，仅保存在本机
- 人脸照片管理、签退跳转
- 常用位置收藏，可从地图选择页保存并复用
- 按账号设置学校单位和学习通客户端标识
- 位置签到随机偏移及超范围自动收紧重试
- 签到设备码本地持久化，遇到设备码重复提示时自动重置
- 设置：签到提醒、群聊提醒、仅显示收藏课程和自动刷新间隔



## 环境要求

- DevEco Studio 5.0 及以上（本项目在 DevEco Studio 26.0 / HarmonyOS 26.0.1 SDK 下验证编译通过）
- 目标 SDK：`5.0.0(12)` 及以上
- 仅申请 `ohos.permission.INTERNET` 权限

## 构建

在项目根目录执行：

```powershell
$env:DEVECO_SDK_HOME = 'C:\Program Files\Huawei\DevEco Studio\sdk'
& 'C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat' --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

或直接使用 DevEco Studio 打开项目根目录，选择 `entry` 模块进行构建。

未配置签名时生成的产物为未签名 HAP：

`entry/build/default/outputs/default/entry-default-unsigned.hap`

安装到真机或模拟器前，请在 DevEco Studio 中为项目配置自动签名或手动签名。

## 目录结构

```text
├── AppScope/                         应用级配置与图标
├── entry/src/main/ets/
│   ├── common/                       通用工具（Result、CryptoUtil、AppState、PreferencesStore、Logger）
│   ├── components/                   公共 UI 组件
│   ├── entryability/                 EntryAbility
│   ├── model/                        数据实体与签到模型
│   ├── network/                      网络层（HttpClient、CookieJar、ChaoxingApi、ChaoxingSigners、CaptchaService）
│   └── pages/                        页面（Index、LoginPage、CourseListPage、ActivityListPage、SignPage、SettingsPage）
└── entry/src/main/resources/         资源文件
```

## 说明

本应用仅用于本人课程与签到状态查询及签到学习交流，请遵守课堂考勤规则与相关法律法规。
