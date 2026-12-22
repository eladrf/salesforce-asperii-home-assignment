@IsTest
private class DogApiServiceTest {
    @IsTest
    static void parsesFirstPage() {
        Test.setMock(HttpCalloutMock.class, new DogApiMock());

        Test.startTest();
        DogBreedPage page = DogApiService.getBreeds(1);
        Test.stopTest();

        Assert.areEqual(2, page.breeds.size(), 'Both breeds on the first page should be parsed');
        Assert.areEqual(1, page.currentPage);
        Assert.areEqual(2, page.lastPage);
        Assert.areEqual(3, page.totalRecords);
        Assert.isFalse(page.hasPrevious, 'The first page has no previous page');
        Assert.isTrue(page.hasNext, 'The first page has a next page');

        DogBreed affenpinscher = page.breeds[0];
        Assert.areEqual(DogApiMock.AFFENPINSCHER_ID, affenpinscher.apiId);
        Assert.areEqual('Affenpinscher', affenpinscher.name);
        Assert.areEqual(15.0, affenpinscher.averageLifespan);
        Assert.areEqual(5.0, affenpinscher.maleAverageWeight);
        Assert.areEqual(4.5, affenpinscher.femaleAverageWeight);
        Assert.isTrue(affenpinscher.hypoallergenic);

        // Only "max" is present for the Akita female weight, so that value is used as is
        Assert.areEqual(45, page.breeds[1].femaleAverageWeight);
    }

    @IsTest
    static void parsesLastPageWithMissingValues() {
        Test.setMock(HttpCalloutMock.class, new DogApiMock());

        Test.startTest();
        DogBreedPage page = DogApiService.getBreeds(2);
        Test.stopTest();

        Assert.isTrue(page.hasPrevious);
        Assert.isFalse(page.hasNext, 'The last page has no next page');
        Assert.areEqual(2, page.lastPage, 'Without a "last" value the current page is the last one');
        Assert.isNull(page.breeds[0].averageLifespan, 'An empty range maps to null');
        Assert.isFalse(page.breeds[0].hypoallergenic);
    }

    @IsTest
    static void throwsOnErrorStatus() {
        Test.setMock(HttpCalloutMock.class, new DogApiMock(500));

        Test.startTest();
        try {
            DogApiService.getBreeds(null);
            Assert.fail('A failed callout should throw');
        } catch (DogApiService.DogApiException e) {
            Assert.isTrue(e.getMessage().contains('500'), 'The message should include the status code');
        }
        Test.stopTest();
    }
}