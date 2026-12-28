const SLIDER_SELECTOR = '.promoted .slider, .related .slider';

// Auto-advance only when there are more slides than fit on screen at once.
const MAX_VISIBLE_SLIDES = 5;

// bxSlider rewrites the .promoted markup in place, and Turbolinks caches that
// mutated DOM. Keep the server-rendered markup from the first load and put it
// back before re-initializing on later visits.
let initialPromotedHtml;

function restorePromoted() {
  const $promoted = $('.promoted');
  if (!initialPromotedHtml) {
    initialPromotedHtml = $promoted.html();
  } else {
    $promoted.html(initialPromotedHtml);
  }
}

function initSliders() {
  const $slider = $(SLIDER_SELECTOR);
  const numberOfSlides = $slider.find('> .slide').length;

  $slider.bxSlider({
    slideWidth: 200,
    minSlides: 1,
    maxSlides: MAX_VISIBLE_SLIDES,
    slideMargin: 35,
    captions: true,
    auto: numberOfSlides > MAX_VISIBLE_SLIDES,
    pause: 3000,     // ms between auto transitions
    autoHover: true, // pause auto transitions while hovered
    moveSlides: 1
  });
}

function centerViewport() {
  const maxWidth = parseInt($('.bx-wrapper').css('max-width'), 10);
  $('.bx-viewport').css({
    left: '50%',
    'margin-left': -maxWidth / 2
  });
}

// Bound at module top level, not inside $(function(){...}): with jQuery 3,
// ready callbacks run asynchronously after DOMContentLoaded, which is when
// Turbolinks fires the initial turbolinks:load. A handler registered from a
// ready callback misses it and the slider never initializes on a full load.
$(document).on('turbolinks:load', function() {
  restorePromoted();
  initSliders();
  centerViewport();
});

$(window).on('resize', centerViewport);
