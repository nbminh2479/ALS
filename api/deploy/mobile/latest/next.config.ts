import type { NextConfig } from "next";

// @ts-ignore - Bypass TS(2353) if type definitions are incomplete in this version
const nextConfig: NextConfig = {
  typescript: {
    ignoreBuildErrors: true,
  },
};

export default nextConfig;
