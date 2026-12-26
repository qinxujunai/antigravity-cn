(() => {
  'use strict';

  const AI_PROMPT =
    '请读取 https://github.com/qinxujunai/antigravity-cn 的 AGENTS.md 和 README.md，帮我在当前电脑上按标准流程免改盘安装「Antigravity 中文版」（保留官方客户端签名，应用 A1 克制预设和 35 分钟过期阈值补丁），安装完成后跑完 7 项自动验收并给我结果。';

  const COMMANDS = {
    mac: {
      title: '在 macOS 终端运行这一行命令（支持 Apple Silicon 与 Intel）',
      code: 'curl -fsSL https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.sh | sh',
      footer: '会在本机现场编译生成「Antigravity 中文版.app」，绝不改动官方 /Applications/Antigravity.app。',
      linkText: '查看 install.sh',
      linkHref: 'https://github.com/qinxujunai/antigravity-cn/blob/main/scripts/install.sh'
    },
    win: {
      title: '在 Windows PowerShell 运行这一行命令',
      code: 'irm https://raw.githubusercontent.com/qinxujunai/antigravity-cn/main/scripts/install.ps1 | iex',
      footer: '自动创建无黑框三态启动快捷方式与登录自启计划任务，绝不改动官方安装目录。',
      linkText: '查看 install.ps1',
      linkHref: 'https://github.com/qinxujunai/antigravity-cn/blob/main/scripts/install.ps1'
    }
  };

  const DEMO_CAPTIONS = {
    topbar: '右上角仅占一行清爽指标：剩余额度、当前上下文、生成速度与 Token 总量，悬停查看完整池详情。',
    account: '左下角保留轻巧的一键切号菜单：多个 Pro/Ultra 账号余量一目了然，切换不再翻找设置深层菜单。',
    clean: '没有四视角横条、没有待确认胶囊、没有悬浮球，还原你最熟悉的 Antigravity 原版清爽布局。'
  };

  let currentMethod = 'ai';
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
    document.querySelectorAll('[data-os]').forEach(btn => {
      const active = btn.dataset.os === currentOs;
      btn.classList.toggle('is-selected', active);
      btn.setAttribute('aria-selected', String(active));
    });

    if (currentMethod === 'ai') {
      osGroup.hidden = true;
      panelTitle.textContent = '复制下面这段指令，发给你的 Antigravity / Claude Code / Cursor / Codex';
      commandText.textContent = AI_PROMPT;
      panelFooter.innerHTML =
        '<span>AI 会读取仓库中的 <code>AGENTS.md</code>，自动识别 Node 路径、现场编译启动器并跑完 7 项自检。</span>' +
        '<a class="text-link" href="https://github.com/qinxujunai/antigravity-cn/blob/main/AGENTS.md" target="_blank" rel="noopener">查看 AGENTS.md</a>';
    } else {
      osGroup.hidden = false;
      const spec = COMMANDS[currentOs];
      panelTitle.textContent = spec.title;
      commandText.textContent = spec.code;
      panelFooter.innerHTML =
        `<span>${spec.footer}</span>` +
        `<a class="text-link" href="${spec.linkHref}" target="_blank" rel="noopener">${spec.linkText}</a>`;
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

  document.querySelectorAll('[data-method]').forEach(btn => {
    btn.addEventListener('click', () => {
      currentMethod = btn.dataset.method;
      renderConfigurator();
    });
  });

  document.querySelectorAll('[data-os]').forEach(btn => {
    btn.addEventListener('click', () => {
      currentOs = btn.dataset.os;
      renderConfigurator();
    });
  });

  if (copyBtn) {
    copyBtn.addEventListener('click', () => copyText(commandText.textContent || '', copyBtn));
  }

  if (heroCopyBtn) {
    heroCopyBtn.addEventListener('click', () => copyText(AI_PROMPT, heroCopyBtn));
  }

  renderConfigurator();
})();
