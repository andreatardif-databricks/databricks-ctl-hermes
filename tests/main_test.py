from hermes import main


def test_find_all_taxis():
    taxis = main.find_all_taxis()
    assert taxis.count() > 5


# def test_find_all_users(spark):
#     users = main.find_all_users(spark)
#     assert users.count() == 5
