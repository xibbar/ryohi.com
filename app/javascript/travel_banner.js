document.addEventListener('DOMContentLoaded', () => {
  const banner = document.querySelector('[data-travel-banner]');
  if (!banner) return;

  const photos = [...banner.querySelectorAll('.travel-photo')];
  if (photos.length < 2) return;

  // Rails shuffles the initial set so even the first paint is random.
  let [current, ...remaining] = photos;
  const toggle = banner.querySelector('.travel-toggle');
  const nextButton = banner.querySelector('.travel-next');
  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
  let paused = reducedMotion.matches;
  let timer;

  function advance() {
    remaining = remaining.filter(photo => !photo.complete || photo.naturalWidth);
    if (!remaining.length) remaining = [...photos];
    const choices = remaining.filter(photo => photo !== current && photo.complete && photo.naturalWidth);
    if (!choices.length) return;
    const next = choices[Math.floor(Math.random() * choices.length)];
    remaining.splice(remaining.indexOf(next), 1);

    banner.querySelector('.is-previous')?.classList.remove('is-previous');
    current.classList.add('is-previous');
    current.classList.remove('is-current');
    current.setAttribute('aria-hidden', 'true');
    next.classList.add('is-current');
    next.setAttribute('aria-hidden', 'false');
    current = next;
  }

  function update() {
    clearInterval(timer);
    if (!paused && !document.hidden) timer = setInterval(advance, 10000);
    toggle.textContent = paused ? '▶' : 'Ⅱ';
    toggle.setAttribute('aria-label', paused ? '写真の自動切り替えを再開' : '写真の自動切り替えを停止');
  }

  nextButton.hidden = false;
  nextButton.addEventListener('click', () => {
    advance();
    update();
  });
  toggle.hidden = false;
  toggle.addEventListener('click', () => {
    paused = !paused;
    update();
  });
  document.addEventListener('visibilitychange', update);
  reducedMotion.addEventListener('change', () => {
    paused = reducedMotion.matches;
    update();
  });
  update();
});
