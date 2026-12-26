(() => {
  'use strict';

  const DEMO_CAPTIONS = {
    topbar: '右上角仅占一行清爽指标：剩余额度、当前上下文、生成速度与 Token 总量，悬停查看完整池详情。',
    account: '左下角保留轻巧的一键切号菜单：多个 Pro/Ultra 账号余量一目了然，切换不再翻找设置深层菜单。',
    clean: '没有四视角横条、没有待确认胶囊、没有悬浮球，还原你最熟悉的 Antigravity 原版清爽布局。'
  };

  let currentMethod = 'ai';
  let currentPreset = 'a1';
  let currentLang = 'zh';
  let currentOs = /win/i.test(navigator.userAgent) ? 'win' : 'mac';
  let toastTimer = null;

  const toastEl = document.getElementById('toast');
  const appFrame = document.getElementById('app-frame');
  const demoCaption = document.getElementById('demo-caption');
  const osGroup = document.getElementById('os-group');
  const panelTitle = document.getElementById('panel-title');
  const commandText = document.getElementById('command-text');
  const panelFooter = document.getElementById('panel-footer');
  const copyBtn = document.getElementById('copy-command');
  const heroCopyBtn = document.getElementById('hero-copy-ai');

  function buildAiPrompt() {
    const presetDesc = currentPreset === 'a2' ? 'A2（100% 纯净原版左下角设置）' : 'A1（经典顶栏 + 左下角切号菜单）';
    const langDesc = currentLang === 'native' ? '并加上 --no-chinese（仅保留看板与切号，不注入 DOM 汉化）' : '启用完整简体中文汉化';
    return `请读取 https://github.com/qinxujunai/antigravity-cn 的 AGENTS.md 和 README.md，帮我在当前电脑上按标准流程免改盘安装「Antigravity 中文版」（保留官方客户端签名，预设 ${presetDesc}，${langDesc}，并应用 35 分钟过期阈值补丁），安装完成后跑完 doctor.js 和 7 项自动验收并给我结果。`;
  }

  function buildCliSpec() {
    if (currentOs === 'mac') {
      const args = [];
      if (currentPreset === 'a2') args.push('--preset a2');
      if (currentLang === 'native') args.push('--no-chinese');
      const suffix = args.length ? ` -s -- ${args.join(' ')}` : '';
      return {
        title: '在 macOS 终端运行这一行命令（支持 Apple Silicon 与 Intel，无 git 自动回退）',
        code: `curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.sh | sh${suffix}`,
        footer: '会在本机现场编译生成「Antigravity 中文版.app」，绝不改动官方 /Applications/Antigravity.app。',
        linkText: '查看 install.sh',
        linkHref: 'https://github.com/qinxujunai/antigravity-cn/blob/main/scripts/install.sh'
      };
    }

    const psArgs = [];
    if (currentPreset === 'a2') psArgs.push('-Preset a2');
    if (currentLang === 'native') psArgs.push('-NoChinese');
    const code = psArgs.length
      ? `iex "& { $(irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.ps1) } ${psArgs.join(' ')}"`
      : 'irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.ps1 | iex';
    return {
      title: '在 Windows PowerShell 运行这一行命令（无黑框启动 + UTF-8 BOM）',
      code,
      footer: '自动创建无黑框三态启动快捷方式与登录自启计划任务，绝不改动官方安装目录。',
      linkText: '查看 install.ps1',
      linkHref: 'https://github.com/qinxujunai/antigravity-cn/blob/main/scripts/install.ps1'
    };
  }

  function showToast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add('is-visible');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => {
      toastEl.classList.remove('is-visible');
    }, 2000);
  }

  async function copyText(text, triggerBtn) {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      const ta = document.createElement('textarea');
      ta.value = text;
      ta.style.position = 'fixed';
      ta.style.opacity = '0';
      document.body.appendChild(ta);
      ta.select();
      document.execCommand('copy');
      ta.remove();
    }
    showToast('已复制到剪贴板');
    if (triggerBtn) {
      const orig = triggerBtn.textContent;
      triggerBtn.textContent = '已复制';
      setTimeout(() => {
        triggerBtn.textContent = orig;
      }, 1500);
    }
  }

  function renderConfigurator() {
    document.querySelectorAll('[data-method]').forEach(btn => {
      const active = btn.dataset.method === currentMethod;
      btn.classList.toggle('is-selected', active);
      btn.setAttribute('aria-selected', String(active));
    });
    document.querySelectorAll('[data-preset]').forEach(btn => {
      const active = btn.dataset.preset === currentPreset;
      btn.classList.toggle('is-selected', active);
      btn.setAttribute('aria-selected', String(active));
    });
    document.querySelectorAll('[data-lang]').forEach(btn => {
      const active = btn.dataset.lang === currentLang;
      btn.classList.toggle('is-selected', active);
      btn.setAttribute('aria-selected', String(active));
    });
    document.querySelectorAll('[data-os]').forEach(btn => {
      const active = btn.dataset.os === currentOs;
      btn.classList.toggle('is-selected', active);
      btn.setAttribute('aria-selected', String(active));
    });

    if (currentMethod === 'ai') {
      osGroup.hidden = true;
      panelTitle.textContent = '复制下面这段指令，发给你的 Antigravity / Claude Code / Cursor / Codex';
      commandText.textContent = buildAiPrompt();
      panelFooter.innerHTML =
        '<span>AI 会读取仓库中的 <code>AGENTS.md</code>，自动识别 Node 路径、现场编译启动器并跑完诊断与 7 项自检。</span>' +
        '<a class="text-link" href="https://github.com/qinxujunai/antigravity-cn/blob/main/AGENTS.md" target="_blank" rel="noopener">查看 AGENTS.md</a>';
    } else {
      osGroup.hidden = false;
      const spec = buildCliSpec();
      panelTitle.textContent = spec.title;
      commandText.textContent = spec.code;
      panelFooter.innerHTML =
        `<span>${spec.footer}</span>` +
        `<a class="text-link" href="${spec.linkHref}" target="_blank" rel="noopener">${spec.linkText}</a>`;
    }
  }

  async function hydrateManifest() {
    try {
      const res = await fetch('./manifest.json', { cache: 'no-store' });
      if (!res.ok) return;
      const data = await res.json();
      const vEl = document.getElementById('meta-viewer');
      const iEl = document.getElementById('meta-i18n');
      const rEl = document.getElementById('meta-range');
      const relEl = document.getElementById('release-link');
      if (vEl && data.verifiedViewerTag) vEl.textContent = data.verifiedViewerTag;
      if (iEl && data.i18n?.exactCount) iEl.textContent = Number(data.i18n.exactCount).toLocaleString('en-US');
      if (rEl && data.supportedAppRange) rEl.textContent = data.supportedAppRange;
      if (relEl && data.projectVersion) relEl.textContent = `下载离线发行包 (antigravity-cn-v${data.projectVersion}.zip)`;
    } catch {
      // 离线/失败时保留静态默认值
    }
  }

  document.querySelectorAll('.demo-tab').forEach(tab => {
    tab.addEventListener('click', () => {
      const focus = tab.dataset.focus;
      document.querySelectorAll('.demo-tab').forEach(t => {
        const active = t === tab;
        t.classList.toggle('is-active', active);
        t.setAttribute('aria-selected', String(active));
      });
      if (appFrame) appFrame.dataset.focus = focus;
      if (demoCaption && DEMO_CAPTIONS[focus]) demoCaption.textContent = DEMO_CAPTIONS[focus];
    });
  });

  document.querySelectorAll('.theme-btn').forEach(btn => {
    btn.addEventListener('click', () => {
      const theme = btn.dataset.theme;
      document.querySelectorAll('.theme-btn').forEach(b => b.classList.toggle('is-active', b === btn));
      if (appFrame) appFrame.dataset.theme = theme;
    });
  });

  document.querySelectorAll('[data-method]').forEach(btn => {
    btn.addEventListener('click', () => {
      currentMethod = btn.dataset.method;
      renderConfigurator();
    });
  });

  document.querySelectorAll('[data-preset]').forEach(btn => {
    btn.addEventListener('click', () => {
      currentPreset = btn.dataset.preset;
      renderConfigurator();
    });
  });

  document.querySelectorAll('[data-lang]').forEach(btn => {
    btn.addEventListener('click', () => {
      currentLang = btn.dataset.lang;
      renderConfigurator();
    });
  });

  document.querySelectorAll('[data-os]').forEach(btn => {
    btn.addEventListener('click', () => {
      currentOs = btn.dataset.os;
      renderConfigurator();
    });
  });

  if (copyBtn) copyBtn.addEventListener('click', () => copyText(commandText.textContent || '', copyBtn));
  if (heroCopyBtn) heroCopyBtn.addEventListener('click', () => copyText(buildAiPrompt(), heroCopyBtn));

  renderConfigurator();
  void hydrateManifest();
})();
