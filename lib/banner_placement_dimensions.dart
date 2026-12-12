String bannerRecommendedDimensions(String placement) =>
    placement.startsWith('popup') ? '1080 × 1920 px' : '1280 × 400 px';

double bannerFrameAspectRatio(String placement) =>
    placement.startsWith('popup') ? 9 / 16 : 3.2;
