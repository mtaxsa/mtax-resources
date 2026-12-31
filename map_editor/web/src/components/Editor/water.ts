/** The four corners of a sheet of water around the point where it is placed. */
export const waterPoints = (width: number, depth: number) => [
  [-width / 2, -depth / 2, 0],
  [width / 2, -depth / 2, 0],
  [-width / 2, depth / 2, 0],
  [width / 2, depth / 2, 0],
];
