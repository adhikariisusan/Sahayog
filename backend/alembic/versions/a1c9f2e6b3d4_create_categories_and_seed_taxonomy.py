"""create categories and seed taxonomy

Revision ID: a1c9f2e6b3d4
Revises: 924eb14cd0d9
Create Date: 2026-08-26 09:00:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'a1c9f2e6b3d4'
down_revision: Union[str, Sequence[str], None] = '924eb14cd0d9'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


categories_table = sa.table(
    "categories",
    sa.column("id", sa.Integer),
    sa.column("name", sa.String),
    sa.column("slug", sa.String),
    sa.column("description", sa.String),
    sa.column("parent_category_id", sa.Integer),
    sa.column("is_active", sa.Boolean),
    sa.column("sort_order", sa.Integer),
)

# (slug, display name, parent slug or None, sort order within its parent)
TAXONOMY: list[tuple[str, str, str | None, int]] = [
    ("house_help", "House Help", None, 0),
    ("cooking", "Cooking", "house_help", 0),
    ("dish_washing", "Dish Washing", "house_help", 1),
    ("clothes_washing", "Clothes Washing", "house_help", 2),
    ("house_cleaning", "House Cleaning", "house_help", 3),
    ("one_bhk", "1 BHK", "house_cleaning", 0),
    ("two_bhk", "2 BHK", "house_cleaning", 1),
    ("three_bhk", "3 BHK", "house_cleaning", 2),
    ("house_shifting", "House Shifting", None, 1),
    ("small_shift", "Small Shift", "house_shifting", 0),
    ("medium_shift", "Medium Shift", "house_shifting", 1),
    ("large_shift", "Large Shift", "house_shifting", 2),
    ("electrical", "Electrical", None, 2),
    ("lighting", "Lighting", "electrical", 0),
    ("switch_repair", "Switch Repair", "electrical", 1),
    ("fan_repair", "Fan Repair", "electrical", 2),
    ("wiring", "Wiring", "electrical", 3),
    ("power_outlet", "Power Outlet", "electrical", 4),
    ("appliance_electrical_repair", "Appliance Electrical Repair", "electrical", 5),
    ("other_electrical", "Other", "electrical", 6),
    ("plumbing", "Plumbing", None, 3),
    ("leak_repair", "Leak Repair", "plumbing", 0),
    ("pipe_repair", "Pipe Repair", "plumbing", 1),
    ("tap_repair", "Tap Repair", "plumbing", 2),
    ("sink_repair", "Sink Repair", "plumbing", 3),
    ("toilet_repair", "Toilet Repair", "plumbing", 4),
    ("water_heater_install", "Water Heater", "plumbing", 5),
    ("drainage", "Drainage", "plumbing", 6),
    ("other_plumbing", "Other", "plumbing", 7),
    ("carpentry", "Carpentry", None, 4),
    ("furniture_repair", "Furniture Repair", "carpentry", 0),
    ("furniture_assembly", "Furniture Assembly", "carpentry", 1),
    ("door_repair", "Door Repair", "carpentry", 2),
    ("cabinet_repair", "Cabinet Repair", "carpentry", 3),
    ("shelf_installation", "Shelf Installation", "carpentry", 4),
    ("other_carpentry", "Other", "carpentry", 5),
    ("painting", "Painting", None, 5),
    ("single_room_painting", "Single Room", "painting", 0),
    ("multiple_rooms_painting", "Multiple Rooms", "painting", 1),
    ("full_house_painting", "Full House", "painting", 2),
    ("touch_up_painting", "Touch-up", "painting", 3),
    ("other_painting", "Other", "painting", 4),
    ("appliance_repair", "Appliance Repair", None, 6),
    ("washing_machine_repair", "Washing Machine", "appliance_repair", 0),
    ("refrigerator_repair", "Refrigerator", "appliance_repair", 1),
    ("microwave_repair", "Microwave", "appliance_repair", 2),
    ("air_conditioner_repair", "Air Conditioner", "appliance_repair", 3),
    ("water_heater_repair", "Water Heater", "appliance_repair", 4),
    ("other_appliance_repair", "Other", "appliance_repair", 5),
    ("moving_and_delivery", "Moving & Delivery", None, 7),
    ("small_item_move", "Small Item Move", "moving_and_delivery", 0),
    ("furniture_move", "Furniture Move", "moving_and_delivery", 1),
    ("local_delivery", "Local Delivery", "moving_and_delivery", 2),
    ("pickup_and_drop", "Pickup & Drop", "moving_and_delivery", 3),
    ("loading_and_unloading", "Loading & Unloading", "moving_and_delivery", 4),
    ("beauty_and_personal_care", "Beauty & Personal Care", None, 8),
    ("haircut", "Haircut", "beauty_and_personal_care", 0),
    ("makeup", "Makeup", "beauty_and_personal_care", 1),
    ("home_salon", "Home Salon", "beauty_and_personal_care", 2),
    ("other_beauty", "Other", "beauty_and_personal_care", 3),
    ("tutoring", "Tutoring", None, 9),
    ("school_subject", "School Subject", "tutoring", 0),
    ("language", "Language", "tutoring", 1),
    ("computer", "Computer", "tutoring", 2),
    ("music", "Music", "tutoring", 3),
    ("other_tutoring", "Other", "tutoring", 4),
    ("gardening", "Gardening", None, 10),
    ("garden_cleaning", "Garden Cleaning", "gardening", 0),
    ("plant_care", "Plant Care", "gardening", 1),
    ("landscaping", "Landscaping", "gardening", 2),
    ("other_gardening", "Other", "gardening", 3),
    ("pest_control", "Pest Control", None, 11),
    ("insect_control", "Insect Control", "pest_control", 0),
    ("rodent_control", "Rodent Control", "pest_control", 1),
    ("termite_control", "Termite Control", "pest_control", 2),
    ("other_pest_control", "Other", "pest_control", 3),
    ("other", "Other", None, 12),
]


def upgrade() -> None:
    op.create_table(
        "categories",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("name", sa.String(), nullable=False),
        sa.Column("slug", sa.String(), nullable=False),
        sa.Column("description", sa.String(), nullable=True),
        sa.Column("parent_category_id", sa.Integer(), nullable=True),
        sa.Column("is_active", sa.Boolean(), nullable=False),
        sa.Column("sort_order", sa.Integer(), nullable=False),
        sa.Column("created_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False),
        sa.Column(
            "updated_at", sa.DateTime(), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["parent_category_id"], ["categories.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_categories_slug"), "categories", ["slug"], unique=True)

    # Multi-pass insert: a category can't be inserted until its parent's id
    # is known, and the taxonomy is up to 3 levels deep (e.g. House Help ->
    # House Cleaning -> 2 BHK), so this loops until every row has landed
    # rather than assuming a fixed depth.
    bind = op.get_bind()
    slug_to_id: dict[str, int] = {}
    remaining = list(TAXONOMY)
    while remaining:
        still_remaining = []
        for slug, name, parent_slug, sort_order in remaining:
            if parent_slug is not None and parent_slug not in slug_to_id:
                still_remaining.append((slug, name, parent_slug, sort_order))
                continue
            parent_id = slug_to_id[parent_slug] if parent_slug else None
            inserted_id = bind.execute(
                categories_table.insert()
                .values(
                    name=name,
                    slug=slug,
                    parent_category_id=parent_id,
                    is_active=True,
                    sort_order=sort_order,
                )
                .returning(categories_table.c.id)
            ).scalar_one()
            slug_to_id[slug] = inserted_id
        if len(still_remaining) == len(remaining):
            raise RuntimeError(f"Unresolvable parent slugs in category seed: {still_remaining}")
        remaining = still_remaining


def downgrade() -> None:
    op.drop_index(op.f("ix_categories_slug"), table_name="categories")
    op.drop_table("categories")
