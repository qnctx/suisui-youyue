# Android 云端 Maven Central 限流排查

日期：2026-12-07（Asia/Shanghai）。

## 最小复现、预期与实际

- Ubuntu24.04、Flutter3.50.1、Gradle9.5.0、AGP9.1.1、flutter_local_notifications23.0.4。
- [失败作业](https://github.com/qnctx/suisui-youyue/actions/runs/47845366724)。本机同源码release编译成功，云端插件 `:flutter_local_notifications` 的 buildscript 依赖下载对 Maven Central 返回HTTP429。
- 既有方案只在beforeSettings添加pluginManagement和dependencyResolutionManagement镜像；自动重试仍访问插件自身buildscript里的repo.maven.apache.org，例如protobuf-java3.25.5、gson2.11.0。
- 预期：项目依赖与插件构建脚本都通过Google官方HTTPS镜像解析Maven Central，保留Android Google仓库与GradlePluginPortal。
- 改法：同时配置beforeSettings和beforeProject，监听已有及之后新增的MavenArtifactRepository，把两个Maven Central域名改写为镜像，并为各层仓库预置镜像。

## 20组实际GitHub搜索

各组通过GitHub连接器实际请求sort:stars-desc，最多3项。多数精确长短语没有仓库名/说明匹配；不把这些结果当作全站代码搜索。实际机制再对照高Star的Gradle官方仓库与文档。

| # | 查询 | 返回数 | 实际返回 |
| ---: | --- | ---: | --- |
| 1 | [Gradle init script mirror](https://github.com/search?type=repositories&q=Gradle%20init%20script%20mirror%20sort%3Astars-desc) | 0 | 无结果 |
| 2 | [Gradle Maven Central 429](https://github.com/search?type=repositories&q=Gradle%20Maven%20Central%20429%20sort%3Astars-desc) | 0 | 无结果 |
| 3 | [Gradle beforeSettings repositories](https://github.com/search?type=repositories&q=Gradle%20beforeSettings%20repositories%20sort%3Astars-desc) | 0 | 无结果 |
| 4 | [Gradle beforeProject buildscript repositories](https://github.com/search?type=repositories&q=Gradle%20beforeProject%20buildscript%20repositories%20sort%3Astars-desc) | 0 | 无结果 |
| 5 | [Gradle MavenArtifactRepository configureEach](https://github.com/search?type=repositories&q=Gradle%20MavenArtifactRepository%20configureEach%20sort%3Astars-desc) | 0 | 无结果 |
| 6 | [Gradle pluginManagement dependencyResolutionManagement](https://github.com/search?type=repositories&q=Gradle%20pluginManagement%20dependencyResolutionManagement%20sort%3Astars-desc) | 3 | [suskidawid04-lab/settings.gradle.kts](https://github.com/suskidawid04-lab/settings.gradle.kts)、[hichamx51-wq/settings.gradle.kts](https://github.com/hichamx51-wq/settings.gradle.kts)、[sawa09com-cmd/settings.gradle](https://github.com/sawa09com-cmd/settings.gradle) |
| 7 | [Gradle repositories whenObjectAdded](https://github.com/search?type=repositories&q=Gradle%20repositories%20whenObjectAdded%20sort%3Astars-desc) | 0 | 无结果 |
| 8 | [Gradle buildscript mavenCentral mirror](https://github.com/search?type=repositories&q=Gradle%20buildscript%20mavenCentral%20mirror%20sort%3Astars-desc) | 0 | 无结果 |
| 9 | [Flutter Android Maven Central mirror](https://github.com/search?type=repositories&q=Flutter%20Android%20Maven%20Central%20mirror%20sort%3Astars-desc) | 0 | 无结果 |
| 10 | [Flutter local notifications gradle 429](https://github.com/search?type=repositories&q=Flutter%20local%20notifications%20gradle%20429%20sort%3Astars-desc) | 0 | 无结果 |
| 11 | [Google Maven Central storage mirror](https://github.com/search?type=repositories&q=Google%20Maven%20Central%20storage%20mirror%20sort%3Astars-desc) | 0 | 无结果 |
| 12 | [Gradle repository order](https://github.com/search?type=repositories&q=Gradle%20repository%20order%20sort%3Astars-desc) | 3 | [chrisneagu/FTC-Skystone-Dark-Angels-Romania-2020](https://github.com/chrisneagu/FTC-Skystone-Dark-Angels-Romania-2020)、[mercerheather476/turbo-garbanzo](https://github.com/mercerheather476/turbo-garbanzo)、[Saturnremabtc64/supreme-octo-roboticeyx](https://github.com/Saturnremabtc64/supreme-octo-roboticeyx) |
| 13 | [Gradle init.d global repository](https://github.com/search?type=repositories&q=Gradle%20init.d%20global%20repository%20sort%3Astars-desc) | 0 | 无结果 |
| 14 | [Gradle dependency resolution repository redirect](https://github.com/search?type=repositories&q=Gradle%20dependency%20resolution%20repository%20redirect%20sort%3Astars-desc) | 0 | 无结果 |
| 15 | [Gradle artifact resolution cache repositories](https://github.com/search?type=repositories&q=Gradle%20artifact%20resolution%20cache%20repositories%20sort%3Astars-desc) | 3 | [Saturnremabtc64/supreme-octo-roboticeyx](https://github.com/Saturnremabtc64/supreme-octo-roboticeyx)、[big-rome/supreme-octo-roboticeyx](https://github.com/big-rome/supreme-octo-roboticeyx)、[sniten/supreme-octo-roboticeyx](https://github.com/sniten/supreme-octo-roboticeyx) |
| 16 | [Android Gradle plugin transitive dependencies](https://github.com/search?type=repositories&q=Android%20Gradle%20plugin%20transitive%20dependencies%20sort%3Astars-desc) | 0 | 无结果 |
| 17 | [Gradle init script kotlin dsl](https://github.com/search?type=repositories&q=Gradle%20init%20script%20kotlin%20dsl%20sort%3Astars-desc) | 1 | [sqbi-q/android-app-init](https://github.com/sqbi-q/android-app-init) |
| 18 | [Gradle repositoryContent mavenCentral](https://github.com/search?type=repositories&q=Gradle%20repositoryContent%20mavenCentral%20sort%3Astars-desc) | 0 | 无结果 |
| 19 | [Gradle smoke test repository URL](https://github.com/search?type=repositories&q=Gradle%20smoke%20test%20repository%20URL%20sort%3Astars-desc) | 0 | 无结果 |
| 20 | [Maven Central too many requests GitHub Actions](https://github.com/search?type=repositories&q=Maven%20Central%20too%20many%20requests%20GitHub%20Actions%20sort%3Astars-desc) | 0 | 无结果 |

## 打开的参考与取舍

- [gradle/gradle](https://github.com/gradle/gradle)，18970 Star，最近推送2026-12-07T14:10:44Z，Apache-2.0（2026-12-07仓库API）。查阅v9.5.0的[配置注入样例](https://github.com/gradle/gradle/blob/v9.5.0/platforms/documentation/docs/src/snippets/initScripts/configurationInjection/groovy/init.gradle)和[仓库插件样例](https://github.com/gradle/gradle/blob/v9.5.0/platforms/documentation/docs/src/snippets/initScripts/plugins/groovy/init.gradle)，确认初始化阶段可给各项目配置仓库，并通过repositories集合监听处理后续添加项。采用生命周期和仓库监听机制，保留Android仓库与插件仓库，不照搬仅允许单一企业仓库的移除策略。
- [Gradle初始化脚本文档](https://docs.gradle.org/current/userguide/init_scripts.html)当前为9.9.3。9.5.0版本网页未能经浏览工具打开，因此版本兼容以官方v9.5.0样例和本机Gradle9.5.0实际冒烟测试为准。
- [Google官方Maven Central镜像文档](https://docs.cloud.google.com/docs/buildpacks/java#google-cloud-hosted-maven-central-mirror)。使用其HTTPS镜像地址，不引入其他依赖版本或关闭证书校验。
- callbacks/groovy/init.gradle候选路径返回404；未当作已查阅源码。

## 验证

修正位于[CI初始化脚本](../ci/maven-central-mirror.init.gradle)。首轮本机仓库URL冒烟测试通过，但[云端重跑](https://github.com/qnctx/suisui-youyue/actions/runs/47846886906)暴露Flutter included build启用FAIL_ON_PROJECT_REPOS，禁止新增项目仓库。修正为项目仓库只改写已有声明，镜像仅主动加到settings与buildscript。

随后真实Flutter工程的离线解析发现，提前加入pluginManagement仓库会关闭Gradle隐含的Plugin Portal默认项，已显式保留该仓库。初次离线运行还因镜像URL尚无本机缓存而无法解析Kotlin插件；这不记为功能验证成功。

最终本机Gradle9.5.0组合构建冒烟测试通过，覆盖pluginManagement、dependencyResolutionManagement、根/子项目buildscript、后添加的mavenCentral，以及FAIL_ON_PROJECT_REPOS的included build和Plugin Portal；1秒内BUILD SUCCESSFUL。实际Flutter Android工程使用同一初始化脚本联网执行Gradle help，经过app、flutter_local_notifications、flutter_timezone、jni、jni_flutter完整配置，2分15秒BUILD SUCCESSFUL。

最终[云端作业](https://github.com/qnctx/suisui-youyue/actions/runs/47848733560)在beb219d提交通过：镜像配置、Android编译和Android36模拟器原生声音验收全部成功。原生结果为09:17排程、29秒系统默认/内置/导入/录音声音、关屏通知接收器及进程重开保留。此结果证明本次依赖解析与完整CI恢复，不推断外部镜像永不出现可用性问题。
