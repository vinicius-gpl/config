// Visual da Acerola no Headlamp: só cor, canto, sombra e letra; os logos são os do Headlamp.
// JavaScript puro, sem build: o Headlamp executa este arquivo direto. Tokens do acerola-brand (tokens.css).
(() => {
  const { registerAppTheme, registerAppBarAction, React, ReactRedux } = window.pluginLib;
  const DARK = 'Acerola escuro';
  const LIGHT = 'Acerola claro';
  const common = {
    radius: 12,
    buttonTextTransform: 'none',
    fontFamily: ["'DM Sans Variable'", "'DM Sans'", 'system-ui', 'sans-serif'],
  };
  // O menu lateral é escuro nos dois temas, como no Argo CD.
  const sidebar = {
    background: '#13131c',
    color: '#94a3b8',
    selectedBackground: '#cba6f7',
    selectedColor: '#cba6f7',
    actionBackground: '#222332',
  };

  registerAppTheme(
    {
      ...common,
      name: DARK,
      base: 'dark',
      primary: '#cba6f7',
      secondary: '#222332',
      secondaryContrastText: '#f1f5f9',
      text: { primary: '#f1f5f9' },
      link: { color: '#cba6f7' },
      background: { default: '#11111a', surface: '#181824', muted: '#1e1e2d' },
      sidebar,
      navbar: { background: '#181824', color: '#f1f5f9', searchHint: '#94a3b8' },
      terminal: { background: '#0e0e15', foreground: '#f1f5f9', cursor: '#cba6f7' },
    },
    { default: true }
  );
  registerAppTheme({
    ...common,
    name: LIGHT,
    base: 'light',
    primary: '#7c3aed',
    secondary: '#e2e8f0',
    secondaryContrastText: '#0f172a',
    text: { primary: '#0f172a' },
    link: { color: '#7c3aed' },
    background: { default: '#f8fafc', surface: '#ffffff', muted: '#f1f5f9' },
    sidebar,
    navbar: { background: '#ffffff', color: '#0f172a', searchHint: '#64748b' },
  });

  // O que o tema não alcança. Vale só com um tema da Acerola ativo (data-acerola no <html>).
  const style = document.createElement('style');
  style.textContent = `
@font-face {
  font-family: 'DM Sans Variable';
  font-weight: 100 1000;
  font-display: swap;
  src: url('https://cdn.acerola.app/fonts/dm-sans-latin-wght-normal.woff2') format('woff2');
}
html[data-acerola='dark'] { --ac-primary: #cba6f7; --ac-border: #2b2c3d; color-scheme: dark; }
html[data-acerola='light'] { --ac-primary: #7c3aed; --ac-border: #e2e8f0; color-scheme: light; }
html[data-acerola] { scrollbar-color: var(--ac-border) transparent; }
html[data-acerola] .MuiDrawer-paper { scrollbar-color: #2b2c3d transparent; }
html[data-acerola] body { font-family: 'DM Sans Variable', 'DM Sans', system-ui, sans-serif; }
html[data-acerola] .MuiButton-root { font-weight: 800; }
/* Pílula só em botão de texto: os das configurações têm uma miniatura (Box) dentro. */
html[data-acerola] .MuiButton-root:not(:has(.MuiBox-root)) { border-radius: 9999px; }
html[data-acerola] .MuiLink-root { color: var(--ac-primary); }
html[data-acerola] :is(h1, h2, h3) { font-weight: 900; letter-spacing: -0.025em; }
html[data-acerola] .MuiPaper-outlined { border-color: var(--ac-border); }
html[data-acerola] :is(.MuiMenu-paper, .MuiPopover-paper, .MuiDialog-paper) { box-shadow: 0 16px 40px -12px rgb(0 0 0 / 0.55); }
html[data-acerola] .MuiDialog-paper:not(.MuiDialog-paperFullScreen) { border-radius: 32px; }
`;
  document.head.appendChild(style);

  const applyTheme = name => {
    const mode = { [DARK]: 'dark', [LIGHT]: 'light' }[name];
    if (mode) document.documentElement.dataset.acerola = mode;
    else delete document.documentElement.dataset.acerola;
  };
  applyTheme(localStorage.getItem('headlampThemePreference') || DARK);

  // Não mostra nada na barra: só acompanha a troca de tema nas configurações.
  registerAppBarAction(function AcerolaThemeWatcher() {
    const name = ReactRedux.useSelector(state => state.theme.name);
    React.useEffect(() => applyTheme(name), [name]);
    return null;
  });
})();
