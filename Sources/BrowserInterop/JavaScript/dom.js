// Multi-step DOM operations done in one call, saving a Wasm/JS round trip per step.

export function domAnimate(element, property, values, duration, composite, onFinish) {
  const animation = element.animate({ [property]: values }, { duration, fill: "forwards", composite });
  animation.persist();
  if (duration === 0) animation.pause();
  animation.onfinish = () => onFinish();
  return animation;
}

export function domRetargetAnimation(animation, property, values, duration) {
  animation.effect.setKeyframes({ [property]: values });
  animation.effect.updateTiming({ duration });
  animation.currentTime = 0;
  if (duration > 0) animation.play();
}
