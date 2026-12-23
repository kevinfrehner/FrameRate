import { useState } from 'react';

function AddMovie() {
    const [count, setCount] = useState(0);
    return(
        <button>
            Add Movie
        </button>
        function handleClick(){

        }
    );
}

render () {
    return(
        <ParentView style={styles.container}>
            
        </ParentView>
    )
}

const styles = StyleSheet.create({
    container: {
        flex: 1,
        paddingTop: 40,
        backgroundColor: '#ddd'
    }
});

const movie = {
    movieName: '',
    imageUrl: '',
    imageSize: 120,
    directorName: '',
    directorPhotoUrl: '',
    actorNames: '',
    actorPhotoUrl: '',
    castImageSize: 75,
};

export default function Movie() {
    return (
        <>
        <h1>{movie.movieName}</h1>
        <img
            className="poster"
            src={movie.imageUrl}
            alt={'Photo of ' + user.name}
            style={{
                width: movie.imageSize,
                height: movie.imageSize
            }}
        />
        <h2>{movie.directorName}</h2>
        <img
            className="directorPFP"
            src ={movie.directorPhotoUrl}
            alt={'Photo of ' + movie.directorName}
            style={{
                width: movie.castImageSize,
                height: movie.castImageSize,
            }}
        />
    </>
    );
}


export default function MyApp() {
    return (
        <div>
            <h1>Movie Review Application</h1>
            <MyButton />
        </div>
    );
}