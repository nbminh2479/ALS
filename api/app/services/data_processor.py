"""
Service xử lý dữ liệu từ Supabase.
Fetch và transform data từ bảng user_interaction_logs.
"""


class DataProcessor:
    """Lấy và xử lý dữ liệu tương tác từ Supabase."""

    async def fetch_all_interactions(self) -> list:
        """
        Lấy toàn bộ interaction logs từ Supabase cho training.
        Sử dụng service_role key để bypass RLS.
        """
        # TODO: Implement Supabase query
        return []

    async def fetch_user_interactions(self, user_id: str) -> list:
        """Lấy interaction logs của 1 user cụ thể cho inference."""
        # TODO: Implement
        return []

    async def fetch_lesson_metadata(self) -> list:
        """Lấy metadata tất cả lessons (topic, duration, rating, ...)."""
        # TODO: Implement
        return []
