"""The district around the old mill. Built in the same scene, at the same scale."""

from . import corners, foliage, freight, garden, market, school, streets, terrain, works
from .kit import Copies


def assemble(houses):
    copies = Copies()
    streets.ground()
    streets.markings()
    streets.gutters()
    streets.service()
    terrain.perimeter()
    terrain.high_path()
    freight.build(copies)
    school.build(copies)
    market.build(copies)
    works.build(copies)
    garden.build(copies, houses)
    corners.build(copies)
    foliage.build(copies)
