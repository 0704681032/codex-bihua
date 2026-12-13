{{flutter_js}}
{{flutter_build_config}}

// Flutter 构建时会把上面两行替换成加载器和构建配置，下面是本应用的加载入口。
//
// canvasKitBaseUrl：渲染器默认从 www.gstatic.com 加载（约 5~7 MB），墙内直连
// 不可达时页面一直白屏。改为从本站的 canvaskit/ 目录取——该目录随 build/web
// 一起部署，服务器须以 application/wasm 返回 .wasm（见 README「Web 构建与部署」）。
//
// 不要删掉本文件：删除后会退回 gstatic.com。tools/package_web.py 会校验这一点。
(function () {
  const loading = document.getElementById("flutter-loading");

  function hideLoading() {
    if (loading && loading.parentNode) {
      loading.parentNode.removeChild(loading);
    }
  }

  function showLoadError(error) {
    console.error("Flutter failed to start:", error);
    if (!loading) {
      return;
    }
    loading.removeAttribute("aria-busy");
    loading.dataset.state = "error";
    const button = loading.querySelector("button");
    if (button) {
      button.addEventListener("click", () => location.reload());
    }
  }

  // 用回调方式加载入口时，加载器不会把脚本的网络错误变成 Promise 拒绝，
  // 必须自己监听（资源加载错误不冒泡，只能走捕获阶段）。
  window.addEventListener(
    "error",
    (event) => {
      const target = event.target;
      if (
        target instanceof HTMLScriptElement &&
        target.src.includes("main.dart.js")
      ) {
        showLoadError(new Error("main.dart.js could not be loaded"));
      }
    },
    true,
  );

  _flutter.loader
    .load({
      config: {
        // 相对 <base href> 解析，部署在子路径下同样有效。
        canvasKitBaseUrl: "canvaskit/",
      },
      onEntrypointLoaded: async function (engineInitializer) {
        // 加载器不等待这个回调，它抛出的异常不会进上面的 .catch。
        try {
          const appRunner = await engineInitializer.initializeEngine();
          await appRunner.runApp();
          // runApp() 返回时首帧还没上屏，再等两帧才撤掉占位页。
          await new Promise((resolve) =>
            requestAnimationFrame(() => requestAnimationFrame(resolve)),
          );
          hideLoading();
        } catch (error) {
          showLoadError(error);
        }
      },
    })
    .catch(showLoadError);
})();
