"use client";

import { useState } from "react";
import {
  ResponsiveContainer,
  AreaChart,
  Area,
  XAxis,
  YAxis,
  Tooltip,
  CartesianGrid,
  BarChart,
  Bar,
} from "recharts";
import { TrendingUp, Headphones, Award, Calendar } from "lucide-react";

interface ListeningDataPoint {
  date: string;
  listens: number;
}

interface TopLesson {
  id: string;
  title: string;
  listenCount: number;
}

interface CreatorAnalyticsChartProps {
  data: ListeningDataPoint[];
  topLessons: TopLesson[];
  totalListens: number;
}

export default function CreatorAnalyticsChart({
  data,
  topLessons,
  totalListens,
}: CreatorAnalyticsChartProps) {
  const [activeTab, setActiveTab] = useState<"trend" | "top">("trend");

  return (
    <div className="bg-white rounded-3xl p-6 sm:p-8 border border-gray-100 shadow-sm hover:shadow-md transition-shadow">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6">
        <div>
          <div className="flex items-center gap-2">
            <span className="p-2 bg-indigo-50 text-indigo-600 rounded-xl">
              <TrendingUp className="w-5 h-5" />
            </span>
            <h2 className="text-xl font-bold text-gray-900">Thống kê Lượt nghe Kênh</h2>
          </div>
          <p className="text-xs text-gray-500 mt-1">
            Tổng số <span className="font-bold text-gray-900">{totalListens.toLocaleString("vi-VN")}</span> lượt nghe trên toàn bộ bài học
          </p>
        </div>

        {/* Tab Controls */}
        <div className="flex items-center p-1 bg-gray-100/80 rounded-xl text-xs font-bold self-start sm:self-auto">
          <button
            onClick={() => setActiveTab("trend")}
            className={`px-4 py-2 rounded-lg transition-all ${
              activeTab === "trend"
                ? "bg-white text-indigo-600 shadow-sm"
                : "text-gray-500 hover:text-gray-900"
            }`}
          >
            Xu hướng nghe
          </button>
          <button
            onClick={() => setActiveTab("top")}
            className={`px-4 py-2 rounded-lg transition-all ${
              activeTab === "top"
                ? "bg-white text-indigo-600 shadow-sm"
                : "text-gray-500 hover:text-gray-900"
            }`}
          >
            Top bài học
          </button>
        </div>
      </div>

      {activeTab === "trend" ? (
        <div className="h-[280px] w-full">
          <ResponsiveContainer width="100%" height="100%">
            <AreaChart data={data} margin={{ top: 10, right: 10, left: -20, bottom: 0 }}>
              <defs>
                <linearGradient id="colorListens" x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%" stopColor="#6366f1" stopOpacity={0.4} />
                  <stop offset="95%" stopColor="#6366f1" stopOpacity={0.0} />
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
                stroke="#6366f1"
                strokeWidth={3}
                fillOpacity={1}
                fill="url(#colorListens)"
              />
            </AreaChart>
          </ResponsiveContainer>
        </div>
      ) : (
        <div className="space-y-4">
          {topLessons.length === 0 ? (
            <p className="text-xs text-gray-400 italic py-8 text-center">Chưa có bài học nào có lượt nghe.</p>
          ) : (
            topLessons.map((lesson, idx) => (
              <div
                key={lesson.id}
                className="flex items-center justify-between p-3 rounded-2xl bg-gray-50 border border-gray-100 hover:border-indigo-100 hover:bg-indigo-50/30 transition-all"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <span
                    className={`w-7 h-7 rounded-xl flex items-center justify-center text-xs font-bold ${
                      idx === 0
                        ? "bg-amber-100 text-amber-700"
                        : idx === 1
                        ? "bg-slate-200 text-slate-700"
                        : "bg-orange-100 text-orange-700"
                    }`}
                  >
                    #{idx + 1}
                  </span>
                  <p className="text-sm font-bold text-gray-900 truncate" title={lesson.title}>
                    {lesson.title}
                  </p>
                </div>
                <div className="flex items-center gap-1.5 text-sm font-extrabold text-indigo-600 bg-indigo-50 px-3 py-1 rounded-xl">
                  <Headphones className="w-4 h-4 text-indigo-500" />
                  {lesson.listenCount.toLocaleString("vi-VN")}
                </div>
              </div>
            ))
          )}
        </div>
      )}
    </div>
  );
}
