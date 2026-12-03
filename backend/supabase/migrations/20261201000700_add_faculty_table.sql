CREATE TABLE public.faculty (
    id UUID PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    designation TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    phone TEXT,
    room TEXT,
    department_id UUID NOT NULL REFERENCES public.departments(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_faculty_department_id
ON public.faculty(department_id);

-- Enable Row Level Security
ALTER TABLE public.faculty ENABLE ROW LEVEL SECURITY;

-- Direct access from client roles is not allowed
REVOKE ALL ON TABLE public.faculty FROM anon, authenticated;