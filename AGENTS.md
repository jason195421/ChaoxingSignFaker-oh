# 项目开发规范

- 使用 `safeCallOutcome` 与 `runCatching` 处理异常，业务逻辑中不使用散落的 `try-catch`；`try-catch` 仅允许出现在 `common/Result.ets` 等底层封装中，Promise 取消或中断应继续传播。
- 使用 `checkPredictable` 和 `requirePredictable`，不使用标准库的 `assert`；两个辅助函数位于 `common/Result.ets`，检查失败时抛出 `ChaoxingPredictableException`。
- 生成代码时不生成注释。
- 不要使用 `SharedPreference`，本地持久化统一使用 `@kit.ArkData` 的 `preferences`。
- 程序的单元测试为空，请勿进行测试。
- AI在尝试构建项目时，请勿将构建输出的重定向log文件放在项目目录里面（例如build-result.txt），即使是.gitignore目录也不行，请放在%TEMP%或其他位置，但buildDir无需更改。
- 布尔型变量命名应以 `is` 开头。
