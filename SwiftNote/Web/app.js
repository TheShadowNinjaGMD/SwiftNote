// SwiftNote's rendered view. Everything here runs from the app bundle; nothing is fetched from the internet.
(function () {
  var send = function (m) { window.webkit.messageHandlers.app.postMessage(m); };
  var mermaidLoad = null;

  function loadMermaid() {
    if (mermaidLoad) return mermaidLoad;
    mermaidLoad = new Promise(function (resolve, reject) {
      var s = document.createElement('script');
      s.src = 'swiftnote-web://app/mermaid.min.js';
      s.onload = function () { resolve(window.mermaid); };
      s.onerror = reject;
      document.head.appendChild(s);
    });
    return mermaidLoad;
  }

  function renderMath(root) {
    if (!window.katex) return;
    root.querySelectorAll('[data-tex]').forEach(function (el) {
      try {
        window.katex.render(el.getAttribute('data-tex'), el, {
          displayMode: el.classList.contains('block'), throwOnError: false, strict: 'ignore', output: 'html', trust: false
        });
      } catch (e) { /* keeps the plain LaTeX text */ }
    });
  }

  function renderDiagrams(root) {
    var nodes = Array.prototype.slice.call(root.querySelectorAll('pre.mermaid'));
    if (!nodes.length) return;
    var dark = window.matchMedia('(prefers-color-scheme: dark)').matches;
    loadMermaid().then(function (mermaid) {
      mermaid.initialize({ startOnLoad: false, securityLevel: 'strict', theme: dark ? 'dark' : 'default' });
      nodes.forEach(function (node, i) {
        var source = node.textContent;
        mermaid.render('mmd' + Date.now() + '_' + i, source).then(function (out) {
          node.outerHTML = out.svg;
        }).catch(function (err) {
          node.outerHTML = '<div class="error">Diagram error: ' + String(err && err.message || err).replace(/[<>&]/g, '') + '</div>';
        });
      });
    }).catch(function () {});
  }

  window.setBody = function (html) {
    var y = window.scrollY;
    document.body.innerHTML = html;
    renderMath(document.body);
    renderDiagrams(document.body);
    window.scrollTo(0, y);
  };

  document.addEventListener('click', function (e) {
    var t = e.target;
    var box = t.closest('input[data-offset], .cancelled[data-offset]');
    if (box) { e.preventDefault(); send({ type: 'toggle', offset: Number(box.getAttribute('data-offset')) }); return; }
    var copy = t.closest('button[data-copy]');
    if (copy) {
      var code = copy.closest('.code').querySelector('code');
      send({ type: 'copy', text: code ? code.textContent : '' });
      var old = copy.textContent; copy.textContent = 'Copied';
      setTimeout(function () { copy.textContent = old; }, 1200);
      return;
    }
    var link = t.closest('a[href]');
    if (link) {
      e.preventDefault();
      var href = link.getAttribute('href');
      if (href.charAt(0) === '#') return;
      send({ type: 'open', url: href });
    }
  });
  send({ type: 'ready' });
})();
