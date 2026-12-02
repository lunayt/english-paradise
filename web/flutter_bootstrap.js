// Flutter 网页版启动脚本（构建时占位符会被替换）。
//
// 相比默认版本多做一件事：Flutter 首帧渲染完成后给 <body> 加 app-ready，
// 用来淡出 index.html 里的“正在准备学习乐园…”启动画面。
//
// 注意：这里**不**注册 Flutter 自带的 flutter_service_worker.js——
// 它在 Flutter 3.29+ 已经变成「卸载旧缓存并刷新页面」的收尾脚本，
// 离线缓存改由我们自己写的 sw.js 负责（在 index.html 里注册）。
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
    document.body.classList.add('app-ready');
    const splash = document.getElementById('app-splash');
    if (splash) {
      splash.addEventListener('transitionend', () => splash.remove());
      // 兜底：万一 transitionend 没触发，1 秒后也强制移除。
      setTimeout(() => splash.remove(), 1000);
    }
  },
});
