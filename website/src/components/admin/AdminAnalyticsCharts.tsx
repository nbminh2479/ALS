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
  Legend,
} from "recharts";
import { TrendingUp, Users, BookOpen, ShieldCheck, Activity } from "lucide-react";

interface AdminAnalyticsChartsProps {
  userRoleData: { role: string; count: number; label: string }[];
  moderationTrendData: { date: string; approved: number; pending: number }[];
  totalUsers: number;
  totalLessons: number;
}

export default function AdminAnalyticsCharts({
  userRoleData,
  moderationTrendData,
  totalUsers,
  totalLessons,
}: AdminAnalyticsChartsProps) {
  const [activeTab, setActiveTab] = useState<"users" | "moderation">("users");

  return (
    <div className="bg-white rounded-3xl p-6 sm:p-8 border border-gray-100 shadow-sm hover:shadow-md transition-shadow">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-6">
        <div>
          <div className="flex items-center gap-2">
            <span className="p-2 bg-indigo-50 text-indigo-600 rounded-xl">
              <Activity className="w-5 h-5" />
            </span>
            <h2 className="text-xl font-extrabold text-gray-900">Thống kê & Phân tích Hệ thống</h2>
          </div>
          <p className="text-xs text-gray-500 mt-1">
            Biểu đồ giám sát hoạt động người dùng và tiến độ duyệt nội dung toàn hệ thống
          </p>
        </div>

        {/* Tab Switcher */}
        <div className="flex items-center p-1 bg-gray-100/80 rounded-2xl text-xs font-bold self-start sm:self-auto">
          <button
            onClick={() => setActiveTab("users")}
            className={`px-4 py-2 rounded-xl transition-all ${
              activeTab === "users"
                ? "bg-white text-indigo-600 shadow-xs"
                : "text-gray-500 hover:text-gray-900"
            }`}
          >
            Phân bố Người dùng
          </button>
          <button
            onClick={() => setActiveTab("moderation")}
            className={`px-4 py-2 rounded-xl transition-all ${
              activeTab === "moderation"
                ? "bg-white text-indigo-600 shadow-xs"
                : "text-gray-500 hover:text-gray-900"
            }`}
          >
            Tiến độ Duyệt Bài
          </button>
        </div>
      </div>

      {activeTab === "users" ? (
        <div className="space-y-6">
          <div className="h-[280px] w-full">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={userRoleData} margin={{ top: 10, right: 10, left: -20, bottom: 0 }}>
                <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#f1f5f9" />
                <XAxis dataKey="label" tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#64748b" }} />
                <YAxis tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#64748b" }} allowDecimals={false} />
                <Tooltip
                  content={({ active, payload, label }) => {
                    if (active && payload && payload.length) {
                      return (
                        <div className="bg-gray-900 text-white p-3 rounded-xl shadow-xl text-xs space-y-1">
                          <p className="font-bold text-gray-300">{label}</p>
                          <p className="text-indigo-400 font-extrabold flex items-center gap-1.5 text-sm">
                            <Users className="w-4 h-4" /> {payload[0].value} người dùng
                          </p>
                        </div>
                      );
                    }
                    return null;
                  }}
                />
                <Bar dataKey="count" fill="#6366f1" radius={[10, 10, 0, 0]} barSize={40} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </div>
      ) : (
        <div className="space-y-6">
          <div className="h-[280px] w-full">
            <ResponsiveContainer width="100%" height="100%">
              <AreaChart data={moderationTrendData} margin={{ top: 10, right: 10, left: -20, bottom: 0 }}>
                <defs>
                  <linearGradient id="colorApproved" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="5%" stopColor="#10b981" stopOpacity={0.4} />
                    <stop offset="95%" stopColor="#10b981" stopOpacity={0.0} />
                  </linearGradient>
                  <linearGradient id="colorPending" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="5%" stopColor="#f59e0b" stopOpacity={0.4} />
                    <stop offset="95%" stopColor="#f59e0b" stopOpacity={0.0} />
                  </linearGradient>
                </defs>
                <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#f1f5f9" />
                <XAxis dataKey="date" tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#64748b" }} />
                <YAxis tickLine={false} axisLine={false} tick={{ fontSize: 11, fill: "#64748b" }} allowDecimals={false} />
                <Tooltip
                  content={({ active, payload, label }) => {
                    if (active && payload && payload.length) {
                      return (
                        <div className="bg-gray-900 text-white p-3 rounded-xl shadow-xl text-xs space-y-1">
                          <p className="font-bold text-gray-300">{label}</p>
                          <p className="text-emerald-400 font-bold">
                            Đã duyệt: {payload[0]?.value || 0} bài
                          </p>
                          <p className="text-amber-400 font-bold">
                            Chờ duyệt: {payload[1]?.value || 0} bài
                          </p>
                        </div>
                      );
                    }
                    return null;
                  }}
                />
                <Legend iconType="circle" wrapperStyle={{ fontSize: "12px", paddingTop: "10px" }} />
                <Area type="monotone" name="Đã duyệt" dataKey="approved" stroke="#10b981" strokeWidth={2.5} fillOpacity={1} fill="url(#colorApproved)" />
                <Area type="monotone" name="Chờ duyệt" dataKey="pending" stroke="#f59e0b" strokeWidth={2.5} fillOpacity={1} fill="url(#colorPending)" />
              </AreaChart>
            </ResponsiveContainer>
          </div>
        </div>
      )}
    </div>
  );
}
