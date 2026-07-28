"use client";

import {
  ResponsiveContainer,
  AreaChart,
  Area,
  XAxis,
  YAxis,
  Tooltip,
  CartesianGrid,
} from "recharts";
import { Headphones, Star, MessageSquare, Activity, Award } from "lucide-react";

interface LessonDetailChartProps {
  data: { date: string; listens: number }[];
  totalListens: number;
  ratingAvg: number;
  commentsCount: number;
}

export default function LessonDetailChart({
  data,
  totalListens,
  ratingAvg,
  commentsCount,
}: LessonDetailChartProps) {
  return (
    <div className="bg-white rounded-3xl p-6 sm:p-8 border border-gray-100 shadow-sm hover:shadow-md transition-shadow">
      <div className="flex items-center justify-between gap-4 mb-6">
        <div>
          <div className="flex items-center gap-2">
            <span className="p-2 bg-indigo-50 text-indigo-600 rounded-xl">
              <Activity className="w-5 h-5" />
            </span>
            <h2 className="text-xl font-bold text-gray-900">Biểu đồ Phân tích Bài học</h2>
          </div>
          <p className="text-xs text-gray-500 mt-1">Biểu đồ tăng trưởng lượt nghe theo thời gian</p>
        </div>

        <div className="flex items-center gap-2">
          <span className="px-3 py-1.5 bg-emerald-50 text-emerald-700 text-xs font-bold rounded-xl border border-emerald-100 flex items-center gap-1">
            <Award className="w-3.5 h-3.5 text-emerald-600" /> Đang hoạt động
          </span>
        </div>
      </div>

      {/* KPI Cards Mini */}
      <div className="grid grid-cols-3 gap-3 mb-6">
        <div className="p-3.5 rounded-2xl bg-indigo-50/50 border border-indigo-100/60 flex flex-col justify-center">
          <span className="text-[11px] text-gray-500 font-semibold flex items-center gap-1">
            <Headphones className="w-3.5 h-3.5 text-indigo-500" /> Tổng Lượt nghe
          </span>
          <span className="text-lg font-extrabold text-indigo-900 mt-0.5">
            {totalListens.toLocaleString("vi-VN")}
          </span>
        </div>

        <div className="p-3.5 rounded-2xl bg-amber-50/50 border border-amber-100/60 flex flex-col justify-center">
          <span className="text-[11px] text-gray-500 font-semibold flex items-center gap-1">
            <Star className="w-3.5 h-3.5 text-amber-500 fill-amber-500" /> Đánh giá TB
          </span>
          <span className="text-lg font-extrabold text-amber-900 mt-0.5">
            {ratingAvg && Number(ratingAvg) > 0 ? `${Number(ratingAvg).toFixed(1)} / 5` : "Chưa có"}
          </span>
        </div>

        <div className="p-3.5 rounded-2xl bg-purple-50/50 border border-purple-100/60 flex flex-col justify-center">
          <span className="text-[11px] text-gray-500 font-semibold flex items-center gap-1">
            <MessageSquare className="w-3.5 h-3.5 text-purple-500" /> Bình luận
          </span>
          <span className="text-lg font-extrabold text-purple-900 mt-0.5">
            {commentsCount.toLocaleString("vi-VN")}
          </span>
        </div>
      </div>

      {/* Recharts Area Chart */}
      <div className="h-[220px] w-full">
        <ResponsiveContainer width="100%" height="100%">
          <AreaChart data={data} margin={{ top: 10, right: 10, left: -20, bottom: 0 }}>
            <defs>
              <linearGradient id="colorLessonListens" x1="0" y1="0" x2="0" y2="1">
                <stop offset="5%" stopColor="#4f46e5" stopOpacity={0.4} />
                <stop offset="95%" stopColor="#4f46e5" stopOpacity={0.0} />
              </linearGradient>
            </defs>
            <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#f1f5f9" />
            <XAxis
              dataKey="date"
              tickLine={false}
              axisLine={false}
              tick={{ fontSize: 11, fill: "#94a3b8" }}
            />
            <YAxis
              tickLine={false}
              axisLine={false}
              tick={{ fontSize: 11, fill: "#94a3b8" }}
              allowDecimals={false}
            />
            <Tooltip
              content={({ active, payload, label }) => {
                if (active && payload && payload.length) {
                  return (
                    <div className="bg-gray-900 text-white p-3 rounded-xl shadow-xl text-xs space-y-1">
                      <p className="font-bold text-gray-300">{label}</p>
                      <p className="text-indigo-400 font-extrabold flex items-center gap-1.5 text-sm">
                        <Headphones className="w-4 h-4" />
                        {payload[0].value} lượt nghe
                      </p>
                    </div>
                  );
                }
                return null;
              }}
            />
            <Area
              type="monotone"
              dataKey="listens"
              stroke="#4f46e5"
              strokeWidth={3}
              fillOpacity={1}
              fill="url(#colorLessonListens)"
            />
          </AreaChart>
        </ResponsiveContainer>
      </div>
    </div>
  );
}
